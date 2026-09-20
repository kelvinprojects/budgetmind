const { getDb } = require('../db');
const AdminUser = require('../models/AdminUser');
const LoginLog = require('../models/LoginLog');
const User = require('../models/User');
const { issueAdminJWT, requestContext } = require('../middleware/auth');
const { escapeRegex } = require('../utils/mongo');

const sum = (rows, key = 'total') => (rows.length > 0 ? rows[0][key] || 0 : 0);

/** Sums transaction amounts matching a filter. */
async function sumAmount(db, match) {
  const rows = await db
    .collection('transactions')
    .aggregate([{ $match: match }, { $group: { _id: null, total: { $sum: '$amount' } } }])
    .toArray();
  return sum(rows);
}

exports.adminLogin = async (req, res) => {
  const ctx = requestContext(req);
  try {
    const { email, password, otp } = req.body;

    if (!email || !password || !otp) {
      return res.status(400).json({ error: 'Email, password and OTP are all required' });
    }

    const result = await AdminUser.authenticate(email, password, otp);

    if (!result.ok) {
      await LoginLog.record({
        email, scope: 'admin', event: 'login',
        success: false, reason: result.reason, ...ctx,
      });
      // Deliberately uniform message - never reveal which factor failed.
      return res.status(401).json({ error: 'Invalid admin credentials' });
    }

    await AdminUser.touchLogin(result.admin.id);
    const token = issueAdminJWT(result.admin.id, result.admin.email);

    await LoginLog.record({
      email: result.admin.email, scope: 'admin', event: 'login', success: true, ...ctx,
    });

    res.json({
      success: true,
      token,
      admin: AdminUser.toPublic(result.admin),
    });
  } catch (error) {
    console.error('Admin login error:', error);
    res.status(500).json({ error: 'Admin login failed' });
  }
};

exports.getAdminStats = async (req, res) => {
  try {
    const db = await getDb();

    const [users, accounts, transactionCount, categoryCount] = await Promise.all([
      db.collection('users').find({}).toArray(),
      db.collection('accounts').find({ is_active: true }).toArray(),
      db.collection('transactions').find({}).toArray(),
      db.collection('categories').find({}).toArray(),
    ]);

    const confirmed = { status: 'confirmed', is_adjustment: false };
    const [moneyIn, moneyOut] = await Promise.all([
      sumAmount(db, { ...confirmed, type: { $in: ['income', 'loan_received'] } }),
      sumAmount(db, { ...confirmed, type: { $in: ['expense', 'loan_repayment'] } }),
    ]);

    const totalBalance = accounts.reduce((acc, a) => acc + (a.current_balance || 0), 0);
    const userCount = users.length;

    const since24h = new Date(Date.now() - 24 * 60 * 60 * 1000);
    const since7d = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);

    const newUsers7d = users.filter(
      (u) => u.created_at && new Date(u.created_at) >= since7d
    ).length;

    const txns24h = transactionCount.filter(
      (t) => t.created_at && new Date(t.created_at) >= since24h
    ).length;

    const pendingTxns = transactionCount.filter((t) => t.status === 'pending').length;
    const usersWithPin = users.filter((u) => Boolean(u.pin_hash)).length;

    res.json({
      success: true,
      stats: {
        totalUsers: userCount,
        newUsersLast7Days: newUsers7d,
        usersWithPin,
        totalAccounts: accounts.length,
        totalTransactions: transactionCount.length,
        transactionsLast24h: txns24h,
        pendingTransactions: pendingTxns,
        totalCategories: categoryCount.length,
        totalMoneyIn: moneyIn,
        totalMoneyOut: moneyOut,
        netFlow: moneyIn - moneyOut,
        totalBalanceAcrossUsers: totalBalance,
        averageBalancePerUser: userCount > 0 ? totalBalance / userCount : 0,
        averageTransactionsPerUser: userCount > 0 ? transactionCount.length / userCount : 0,
        generatedAt: new Date(),
      },
    });
  } catch (error) {
    console.error('Admin stats error:', error);
    res.status(500).json({ error: 'Failed to build admin stats' });
  }
};

exports.getAllUsers = async (req, res) => {
  try {
    const db = await getDb();
    const limit = Math.min(parseInt(req.query.limit, 10) || 50, 200);
    const offset = parseInt(req.query.offset, 10) || 0;
    const search = (req.query.search || '').trim();

    const filter = {};
    if (search) {
      const rx = new RegExp(escapeRegex(search), 'i');
      filter.$or = [
        { email: rx },
        { full_name: rx },
        { username: rx },
        { phone_number: rx },
      ];
    }

    const users = await db
      .collection('users')
      .find(filter)
      .sort({ created_at: -1 })
      .skip(offset)
      .limit(limit)
      .toArray();

    // Decorate each user with their live totals.
    const enriched = await Promise.all(
      users.map(async (u) => {
        const accounts = await db
          .collection('accounts')
          .find({ user_id: u.id, is_active: true })
          .toArray();
        const txns = await db.collection('transactions').find({ user_id: u.id }).toArray();

        return {
          ...User.toPublic(u),
          accountCount: accounts.length,
          totalBalance: accounts.reduce((acc, a) => acc + (a.current_balance || 0), 0),
          transactionCount: txns.length,
          lastTransactionAt: txns.length
            ? txns
                .map((t) => new Date(t.transaction_date))
                .sort((a, b) => b - a)[0]
            : null,
        };
      })
    );

    res.json({ success: true, users: enriched, limit, offset, count: enriched.length });
  } catch (error) {
    console.error('Admin get users error:', error);
    res.status(500).json({ error: 'Failed to fetch users' });
  }
};

exports.getUserDetail = async (req, res) => {
  try {
    const db = await getDb();
    const { userId } = req.params;

    const user = await User.findById(userId);
    if (!user) return res.status(404).json({ error: 'User not found' });

    const [accounts, transactions, cycles, categories] = await Promise.all([
      db.collection('accounts').find({ user_id: user.id }).toArray(),
      db
        .collection('transactions')
        .find({ user_id: user.id })
        .sort({ transaction_date: -1 })
        .limit(200)
        .toArray(),
      db.collection('budget_cycles').find({ user_id: user.id }).sort({ end_date: -1 }).toArray(),
      db.collection('categories').find({ user_id: user.id }).toArray(),
    ]);

    res.json({
      success: true,
      user: User.toPublic(user),
      accounts,
      transactions,
      cycles,
      categories,
      totals: {
        balance: accounts.reduce((acc, a) => acc + (a.current_balance || 0), 0),
        transactionCount: transactions.length,
      },
    });
  } catch (error) {
    console.error('Admin user detail error:', error);
    res.status(500).json({ error: 'Failed to fetch user detail' });
  }
};

exports.getAllTransactions = async (req, res) => {
  try {
    const db = await getDb();
    const limit = Math.min(parseInt(req.query.limit, 10) || 100, 500);
    const offset = parseInt(req.query.offset, 10) || 0;
    const { type, status, userId } = req.query;

    const filter = {};
    if (type) filter.type = type;
    if (status) filter.status = status;
    if (userId) filter.user_id = userId;

    const transactions = await db
      .collection('transactions')
      .find(filter)
      .sort({ transaction_date: -1 })
      .skip(offset)
      .limit(limit)
      .toArray();

    // Attach the owning user's display name so the admin list is readable.
    const userIds = [...new Set(transactions.map((t) => t.user_id))];
    const users = await db.collection('users').find({ id: { $in: userIds } }).toArray();
    const userMap = new Map(users.map((u) => [u.id, u]));

    const enriched = transactions.map((t) => ({
      ...t,
      user_email: userMap.get(t.user_id)?.email || null,
      user_full_name: userMap.get(t.user_id)?.full_name || null,
    }));

    res.json({ success: true, transactions: enriched, limit, offset, count: enriched.length });
  } catch (error) {
    console.error('Admin get transactions error:', error);
    res.status(500).json({ error: 'Failed to fetch transactions' });
  }
};

exports.getReports = async (req, res) => {
  try {
    const db = await getDb();
    const now = new Date();
    const startOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    const startOfWeek = new Date(startOfToday.getTime() - 7 * 24 * 60 * 60 * 1000);
    const startOfMonth = new Date(now.getFullYear(), now.getMonth(), 1);

    const confirmed = { status: 'confirmed', is_adjustment: false };
    const expenseTypes = { $in: ['expense', 'loan_repayment'] };
    const incomeTypes = { $in: ['income', 'loan_received'] };

    const window = (start) => ({ transaction_date: { $gte: start, $lte: now } });

    const [
      todaySpend, weekSpend, monthSpend,
      todayIncome, weekIncome, monthIncome,
    ] = await Promise.all([
      sumAmount(db, { ...confirmed, type: expenseTypes, ...window(startOfToday) }),
      sumAmount(db, { ...confirmed, type: expenseTypes, ...window(startOfWeek) }),
      sumAmount(db, { ...confirmed, type: expenseTypes, ...window(startOfMonth) }),
      sumAmount(db, { ...confirmed, type: incomeTypes, ...window(startOfToday) }),
      sumAmount(db, { ...confirmed, type: incomeTypes, ...window(startOfWeek) }),
      sumAmount(db, { ...confirmed, type: incomeTypes, ...window(startOfMonth) }),
    ]);

    const allTxns = await db.collection('transactions').find({}).toArray();
    const failedTransactions = allTxns.filter(
      (t) => t.status === 'failed' || t.status === 'pending'
    );

    const userCount = (await db.collection('users').find({}).toArray()).length;
    const loginLogs = await LoginLog.list({ limit: 100 });
    const failedLogins24h = await LoginLog.countFailuresSince(
      new Date(now.getTime() - 24 * 60 * 60 * 1000)
    );

    // Spend per day over the last 7 days, for the trend chart.
    const dailyTrend = [];
    for (let i = 6; i >= 0; i -= 1) {
      const dayStart = new Date(startOfToday.getTime() - i * 24 * 60 * 60 * 1000);
      const dayEnd = new Date(dayStart.getTime() + 24 * 60 * 60 * 1000 - 1);
      const spent = await sumAmount(db, {
        ...confirmed,
        type: expenseTypes,
        transaction_date: { $gte: dayStart, $lte: dayEnd },
      });
      dailyTrend.push({ date: dayStart.toISOString().slice(0, 10), spent });
    }

    res.json({
      success: true,
      reports: {
        spend: { today: todaySpend, week: weekSpend, month: monthSpend },
        income: { today: todayIncome, week: weekIncome, month: monthIncome },
        averages: {
          dailySpendThisWeek: weekSpend / 7,
          spendPerUserThisMonth: userCount > 0 ? monthSpend / userCount : 0,
          transactionValue: allTxns.length
            ? allTxns.reduce((acc, t) => acc + (t.amount || 0), 0) / allTxns.length
            : 0,
        },
        dailyTrend,
        failedTransactions: failedTransactions.slice(0, 50),
        failedTransactionCount: failedTransactions.length,
        failedLoginsLast24h: failedLogins24h,
        loginLogs,
        generatedAt: now,
      },
    });
  } catch (error) {
    console.error('Admin reports error:', error);
    res.status(500).json({ error: 'Failed to build reports' });
  }
};

exports.getAdminProfile = async (req, res) => {
  try {
    const admin = await AdminUser.findById(req.adminId);
    if (!admin) return res.status(404).json({ error: 'Admin not found' });
    res.json({ success: true, admin: AdminUser.toPublic(admin) });
  } catch (error) {
    res.status(500).json({ error: 'Failed to fetch admin profile' });
  }
};

exports.updateAdminCredentials = async (req, res) => {
  try {
    const { email, password, otp } = req.body;

    if (!email && !password && !otp) {
      return res.status(400).json({ error: 'Supply at least one of email, password or otp' });
    }

    const updated = await AdminUser.updateCredentials(req.adminId, { email, password, otp });
    if (!updated) return res.status(404).json({ error: 'Admin not found' });

    res.json({
      success: true,
      admin: AdminUser.toPublic(updated),
      message: 'Admin credentials updated. Use the new values on your next sign-in.',
    });
  } catch (error) {
    console.error('Update admin credentials error:', error);
    res.status(error.status || 500).json({ error: error.message || 'Failed to update credentials' });
  }
};
