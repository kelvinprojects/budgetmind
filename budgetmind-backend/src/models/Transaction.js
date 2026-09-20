const { getDb } = require('../db');
const { v4: uuidv4 } = require('uuid');
const { unwrap } = require('../utils/mongo');

class Transaction {
  static async create(transactionData, options = {}) {
    const {
      userId,
      type,
      amount,
      fromAccountId,
      toAccountId,
      categoryId,
      mindsetTagId,
      status = 'confirmed',
      merchant,
      description,
      transactionDate,
      recurringTemplateId,
      isAdjustment = false,
    } = transactionData;

    const db = await getDb();
    const transaction = {
      id: uuidv4(),
      user_id: userId,
      type,
      amount,
      from_account_id: fromAccountId || null,
      to_account_id: toAccountId || null,
      category_id: categoryId || null,
      mindset_tag_id: mindsetTagId || null,
      status,
      merchant: merchant || null,
      description: description || null,
      transaction_date: transactionDate ? new Date(transactionDate) : new Date(),
      recurring_template_id: recurringTemplateId || null,
      is_adjustment: isAdjustment,
      created_at: new Date(),
      updated_at: new Date(),
    };

    await db.collection('transactions').insertOne(transaction, options);
    return transaction;
  }

  static async findById(transactionId) {
    const db = await getDb();
    return db.collection('transactions').findOne({ id: transactionId });
  }

  static async findByUserId(userId, limit = 100, offset = 0) {
    const db = await getDb();
    const pipeline = [
      { $match: { user_id: userId } },
      { $sort: { transaction_date: -1 } },
      { $skip: offset },
      { $limit: limit },
      {
        $lookup: {
          from: 'categories',
          localField: 'category_id',
          foreignField: 'id',
          as: 'category',
        },
      },
      {
        $lookup: {
          from: 'mindset_tags',
          localField: 'mindset_tag_id',
          foreignField: 'id',
          as: 'mindset',
        },
      },
      {
        $addFields: {
          category_name: { $arrayElemAt: ['$category.name', 0] },
          mindset_name: { $arrayElemAt: ['$mindset.name', 0] },
        },
      },
      { $project: { category: 0, mindset: 0 } },
    ];

    return db.collection('transactions').aggregate(pipeline).toArray();
  }

  static async findByDateRange(userId, startDate, endDate) {
    const db = await getDb();
    const pipeline = [
      {
        $match: {
          user_id: userId,
          status: 'confirmed',
          transaction_date: {
            $gte: new Date(startDate),
            $lte: new Date(endDate),
          },
        },
      },
      { $sort: { transaction_date: -1 } },
      {
        $lookup: {
          from: 'categories',
          localField: 'category_id',
          foreignField: 'id',
          as: 'category',
        },
      },
      {
        $lookup: {
          from: 'mindset_tags',
          localField: 'mindset_tag_id',
          foreignField: 'id',
          as: 'mindset',
        },
      },
      {
        $addFields: {
          category_name: { $arrayElemAt: ['$category.name', 0] },
          mindset_name: { $arrayElemAt: ['$mindset.name', 0] },
        },
      },
      { $project: { category: 0, mindset: 0 } },
    ];

    return db.collection('transactions').aggregate(pipeline).toArray();
  }

  static async updateStatus(transactionId, status, options = {}) {
    const db = await getDb();
    const result = await db.collection('transactions').findOneAndUpdate(
      { id: transactionId },
      {
        $set: {
          status,
          updated_at: new Date(),
        },
      },
      { returnDocument: 'after', ...options }
    );
    return unwrap(result);
  }

  static async findPendingByAmount(userId, amount, accountId, direction = 'from', timeWindowMinutes = 30) {
    const db = await getDb();
    const accountField = direction === 'to' ? 'to_account_id' : 'from_account_id';
    const sinceDate = new Date(Date.now() - timeWindowMinutes * 60 * 1000);

    return db.collection('transactions').findOne({
      user_id: userId,
      status: 'pending',
      amount,
      [accountField]: accountId,
      transaction_date: { $gt: sinceDate },
    }, { sort: { transaction_date: 1 } });
  }

  static async getExpenseAnalyticsByCategory(userId, startDate, endDate) {
    const db = await getDb();
    const result = await db.collection('transactions').aggregate([
      {
        $match: {
          user_id: userId,
          type: 'expense',
          status: 'confirmed',
          is_adjustment: false,
          transaction_date: {
            $gte: new Date(startDate),
            $lte: new Date(endDate),
          },
        },
      },
      {
        $lookup: {
          from: 'categories',
          localField: 'category_id',
          foreignField: 'id',
          as: 'category',
        },
      },
      {
        $group: {
          _id: { $ifNull: [{ $arrayElemAt: ['$category.name', 0] }, 'Uncategorized'] },
          count: { $sum: 1 },
          total: { $sum: '$amount' },
        },
      },
      {
        $project: {
          name: '$_id',
          count: 1,
          total: 1,
          _id: 0,
        },
      },
      { $sort: { total: -1 } },
    ]).toArray();

    return result;
  }

  static async getExpenseAnalyticsByMindset(userId, startDate, endDate) {
    const db = await getDb();
    const result = await db.collection('transactions').aggregate([
      {
        $match: {
          user_id: userId,
          type: 'expense',
          status: 'confirmed',
          is_adjustment: false,
          transaction_date: {
            $gte: new Date(startDate),
            $lte: new Date(endDate),
          },
        },
      },
      {
        $lookup: {
          from: 'mindset_tags',
          localField: 'mindset_tag_id',
          foreignField: 'id',
          as: 'mindset',
        },
      },
      {
        $group: {
          _id: { $ifNull: [{ $arrayElemAt: ['$mindset.name', 0] }, 'Uncategorized'] },
          count: { $sum: 1 },
          total: { $sum: '$amount' },
        },
      },
      {
        $project: {
          name: '$_id',
          count: 1,
          total: 1,
          _id: 0,
        },
      },
      { $sort: { total: -1 } },
    ]).toArray();

    return result;
  }
}

module.exports = Transaction;
