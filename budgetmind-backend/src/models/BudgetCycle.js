const { getDb } = require('../db');
const { v4: uuidv4 } = require('uuid');

class BudgetCycle {
  static async create(userId, startDate, endDate, budgetAmount, paydayRule) {
    const db = await getDb();
    const cycle = {
      id: uuidv4(),
      user_id: userId,
      start_date: new Date(startDate),
      end_date: new Date(endDate),
      budget_amount: parseFloat(budgetAmount),
      payday_rule: paydayRule,
      status: 'active',
      created_at: new Date(),
      updated_at: new Date(),
    };
    await db.collection('budget_cycles').insertOne(cycle);
    return cycle;
  }

  static async findCurrentCycle(userId) {
    const db = await getDb();
    const today = new Date();
    return db.collection('budget_cycles').findOne({
      user_id: userId,
      status: 'active',
      start_date: { $lte: today },
      end_date: { $gte: today },
    });
  }

  static async findById(cycleId) {
    const db = await getDb();
    return db.collection('budget_cycles').findOne({ id: cycleId });
  }

  static async findByUserId(userId) {
    const db = await getDb();
    return db.collection('budget_cycles')
      .find({ user_id: userId })
      .sort({ end_date: -1 })
      .toArray();
  }

  static async getTotalSpent(cycleId, userId) {
    const cycle = await this.findById(cycleId);
    if (!cycle) return 0;

    const db = await getDb();
    const result = await db.collection('transactions').aggregate([
      {
        $match: {
          user_id: userId,
          type: { $in: ['expense', 'loan_repayment'] },
          status: 'confirmed',
          is_adjustment: false,
          transaction_date: {
            $gte: new Date(cycle.start_date),
            $lte: new Date(cycle.end_date),
          },
        },
      },
      {
        $group: {
          _id: null,
          total: { $sum: '$amount' },
        },
      },
    ]).toArray();

    return result.length > 0 ? result[0].total : 0;
  }

  static async getTotalIncome(cycleId, userId) {
    const cycle = await this.findById(cycleId);
    if (!cycle) return 0;

    const db = await getDb();
    const result = await db.collection('transactions').aggregate([
      {
        $match: {
          user_id: userId,
          type: { $in: ['income', 'loan_received'] },
          status: 'confirmed',
          is_adjustment: false,
          transaction_date: {
            $gte: new Date(cycle.start_date),
            $lte: new Date(cycle.end_date),
          },
        },
      },
      {
        $group: {
          _id: null,
          total: { $sum: '$amount' },
        },
      },
    ]).toArray();

    return result.length > 0 ? result[0].total : 0;
  }

  /**
   * Sum of confirmed, non-adjustment spend (expense + loan_repayment) between
   * two instants. Used for "today's spend" and rolling weekly averages.
   */
  static async getSpentBetween(userId, startDate, endDate) {
    const db = await getDb();
    const result = await db.collection('transactions').aggregate([
      {
        $match: {
          user_id: userId,
          type: { $in: ['expense', 'loan_repayment'] },
          status: 'confirmed',
          is_adjustment: false,
          transaction_date: {
            $gte: new Date(startDate),
            $lte: new Date(endDate),
          },
        },
      },
      {
        $group: {
          _id: null,
          total: { $sum: '$amount' },
        },
      },
    ]).toArray();

    return result.length > 0 ? result[0].total : 0;
  }

  /** Spend recorded so far today (local server midnight -> now). */
  static async getTodaySpend(userId, now = new Date()) {
    const startOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 0, 0, 0, 0);
    const endOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 23, 59, 59, 999);
    return this.getSpentBetween(userId, startOfToday, endOfToday);
  }

  static async closeOldCycle(userId) {
    const db = await getDb();
    await db.collection('budget_cycles').updateMany(
      {
        user_id: userId,
        status: 'active',
        end_date: { $lt: new Date() },
      },
      { $set: { status: 'closed', updated_at: new Date() } }
    );
  }
}

module.exports = BudgetCycle;
