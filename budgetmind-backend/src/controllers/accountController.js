const Account = require('../models/Account');
const Transaction = require('../models/Transaction');
const { getClient } = require('../db');

exports.createAccount = async (req, res) => {
  try {
    const { name, type, startingBalance, isFavorite } = req.body;

    if (!name || !type || startingBalance === undefined) {
      return res.status(400).json({ error: 'Missing required fields' });
    }

    const validTypes = ['mpesa', 'bank', 'cash', 'savings', 'sacco', 'investment', 'business', 'other'];
    if (!validTypes.includes(type)) {
      return res.status(400).json({ error: 'Invalid account type' });
    }

    const account = await Account.create(
      req.userId,
      name,
      type,
      parseFloat(startingBalance),
      Boolean(isFavorite)
    );

    res.status(201).json({
      success: true,
      account,
    });
  } catch (error) {
    console.error('Create account error:', error);
    res.status(500).json({ error: 'Failed to create account' });
  }
};

exports.getAccounts = async (req, res) => {
  try {
    const accounts = await Account.findByUserId(req.userId);

    res.json({
      success: true,
      accounts,
    });
  } catch (error) {
    console.error('Get accounts error:', error);
    res.status(500).json({ error: 'Failed to fetch accounts' });
  }
};

exports.getAccountSummary = async (req, res) => {
  try {
    const summary = await Account.getSummaryByUserId(req.userId);

    res.json({
      success: true,
      totalBalance: summary.totalBalance,
      sources: summary.sources,
    });
  } catch (error) {
    console.error('Get account summary error:', error);
    res.status(500).json({ error: 'Failed to fetch account summary' });
  }
};

exports.getAccount = async (req, res) => {
  try {
    const { accountId } = req.params;
    const account = await Account.findById(accountId);

    if (!account || account.user_id !== req.userId) {
      return res.status(404).json({ error: 'Account not found' });
    }

    res.json({
      success: true,
      account,
    });
  } catch (error) {
    console.error('Get account error:', error);
    res.status(500).json({ error: 'Failed to fetch account' });
  }
};

exports.toggleFavorite = async (req, res) => {
  try {
    const { accountId } = req.params;
    const { isFavorite } = req.body;

    const account = await Account.findById(accountId);
    if (!account || account.user_id !== req.userId) {
      return res.status(404).json({ error: 'Account not found' });
    }

    const updatedAccount = await Account.toggleFavorite(accountId, isFavorite);

    res.json({
      success: true,
      account: updatedAccount,
      message: `Account favorite status updated to ${Boolean(isFavorite)}`,
    });
  } catch (error) {
    console.error('Toggle favorite error:', error);
    res.status(500).json({ error: 'Failed to update favorite status' });
  }
};

exports.adjustBalance = async (req, res) => {
  try {
    const { accountId } = req.params;
    const { newBalance, reason } = req.body;

    const account = await Account.findById(accountId);
    if (!account || account.user_id !== req.userId) {
      return res.status(404).json({ error: 'Account not found' });
    }

    const parsedBalance = parseFloat(newBalance);
    const difference = parsedBalance - account.current_balance;

    await require('../db').getDb();
    const client = getClient();
    let session = null;
    if (client && typeof client.startSession === 'function') {
      try {
        session = client.startSession();
      } catch (e) {}
    }

    const opts = session ? { session } : {};

    const executeAdjustment = async (options) => {
      const updatedAccount = await Account.updateBalance(accountId, parsedBalance, options);

      if (difference !== 0) {
        const adjustmentType = difference > 0 ? 'income' : 'expense';

        await Transaction.create(
          {
            userId: req.userId,
            type: adjustmentType,
            amount: Math.abs(difference),
            fromAccountId: adjustmentType === 'expense' ? accountId : null,
            toAccountId: adjustmentType === 'income' ? accountId : null,
            categoryId: null,
            mindsetTagId: null,
            merchant: null,
            description: `Account adjustment: ${reason || 'Manual reconciliation'}`,
            transactionDate: new Date(),
            status: 'confirmed',
            isAdjustment: true,
          },
          options
        );
      }
      return updatedAccount;
    };

    let updated;
    if (session) {
      try {
        await session.withTransaction(async () => {
          updated = await executeAdjustment(opts);
        });
      } finally {
        await session.endSession();
      }
    } else {
      updated = await executeAdjustment({});
    }

    res.json({
      success: true,
      account: updated,
      message: 'Account balance adjusted successfully',
    });
  } catch (error) {
    console.error('Adjust balance error:', error);
    res.status(500).json({ error: 'Failed to adjust account balance' });
  }
};
