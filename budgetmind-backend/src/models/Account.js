const { getDb } = require('../db');
const { v4: uuidv4 } = require('uuid');
const { unwrap } = require('../utils/mongo');

class Account {
  static async create(userId, name, type, startingBalance, isFavorite = false) {
    const db = await getDb();
    const account = {
      id: uuidv4(),
      user_id: userId,
      name,
      type,
      starting_balance: startingBalance,
      current_balance: startingBalance,
      is_favorite: Boolean(isFavorite),
      is_active: true,
      created_at: new Date(),
      updated_at: new Date(),
    };
    await db.collection('accounts').insertOne(account);
    return account;
  }

  static async findById(accountId) {
    const db = await getDb();
    return db.collection('accounts').findOne({ id: accountId });
  }

  static async findByUserId(userId) {
    const db = await getDb();
    return db.collection('accounts')
      .find({ user_id: userId, is_active: true })
      .sort({ is_favorite: -1, created_at: 1 })
      .toArray();
  }

  static async getSummaryByUserId(userId) {
    const accounts = await this.findByUserId(userId);
    const sources = accounts.map((acc) => ({
      id: acc.id,
      name: acc.name,
      type: acc.type,
      balance: acc.current_balance,
      startingBalance: acc.starting_balance,
      isFavorite: Boolean(acc.is_favorite),
      createdAt: acc.created_at,
    }));

    const totalBalance = sources.reduce((sum, s) => sum + s.balance, 0);

    return {
      totalBalance,
      sources,
    };
  }

  static async toggleFavorite(accountId, isFavorite, options = {}) {
    const db = await getDb();
    const result = await db.collection('accounts').findOneAndUpdate(
      { id: accountId },
      {
        $set: {
          is_favorite: Boolean(isFavorite),
          updated_at: new Date(),
        },
      },
      { returnDocument: 'after', ...options }
    );
    return unwrap(result);
  }

  static async updateBalance(accountId, newBalance, options = {}) {
    const db = await getDb();
    const result = await db.collection('accounts').findOneAndUpdate(
      { id: accountId },
      {
        $set: {
          current_balance: newBalance,
          updated_at: new Date(),
        },
      },
      { returnDocument: 'after', ...options }
    );
    return unwrap(result);
  }

  static async adjustBalance(accountId, amount, options = {}) {
    const db = await getDb();
    const result = await db.collection('accounts').findOneAndUpdate(
      { id: accountId },
      {
        $inc: { current_balance: amount },
        $set: { updated_at: new Date() },
      },
      { returnDocument: 'after', ...options }
    );
    return unwrap(result);
  }

  static async recalculateBalance(accountId, options = {}) {
    const db = await getDb();
    const transactions = db.collection('transactions');
    const account = await db.collection('accounts').findOne({ id: accountId });
    if (!account) return null;

    const result = await transactions
      .aggregate([
        {
          $match: {
            status: 'confirmed',
            $or: [
              { from_account_id: accountId },
              { to_account_id: accountId },
            ],
          },
        },
        {
          $project: {
            amount_change: {
              $cond: [
                { $eq: ['$from_account_id', accountId] },
                { $multiply: ['$amount', -1] },
                '$amount',
              ],
            },
          },
        },
        {
          $group: {
            _id: null,
            total: { $sum: '$amount_change' },
          },
        },
      ])
      .toArray();

    const delta = result.length > 0 ? result[0].total : 0;
    const updatedBalance = account.starting_balance + delta;

    const updated = await db.collection('accounts').findOneAndUpdate(
      { id: accountId },
      {
        $set: {
          current_balance: updatedBalance,
          updated_at: new Date(),
        },
      },
      { returnDocument: 'after', ...options }
    );

    return unwrap(updated);
  }
}

module.exports = Account;
