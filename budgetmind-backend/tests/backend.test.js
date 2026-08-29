const assert = require('node:assert/strict');
const { setDb, close } = require('../src/db');
const User = require('../src/models/User');
const Account = require('../src/models/Account');
const Transaction = require('../src/models/Transaction');
const BudgetCycle = require('../src/models/BudgetCycle');
const Category = require('../src/models/Category');

// In-Memory MongoDB Mock for testing without external database dependencies
class MockCollection {
  constructor(name) {
    this.name = name;
    this.docs = [];
  }

  _match(doc, query) {
    if (!query || Object.keys(query).length === 0) return true;

    for (const [key, expected] of Object.entries(query)) {
      if (key === '$or' && Array.isArray(expected)) {
        const anyMatch = expected.some((subQuery) => this._match(doc, subQuery));
        if (!anyMatch) return false;
        continue;
      }

      if (expected && typeof expected === 'object' && !(expected instanceof Date)) {
        for (const [op, val] of Object.entries(expected)) {
          if (op === '$in' && Array.isArray(val)) {
            if (!val.includes(doc[key])) return false;
            continue;
          }

          let docVal = doc[key];
          let compVal = val;
          if (
            docVal instanceof Date ||
            compVal instanceof Date ||
            (typeof docVal === 'string' && key.includes('date'))
          ) {
            const d1 = new Date(docVal).getTime();
            const d2 = new Date(compVal).getTime();
            if (!isNaN(d1) && !isNaN(d2)) {
              docVal = d1;
              compVal = d2;
            }
          }

          if (op === '$lte' && !(docVal <= compVal)) return false;
          if (op === '$gte' && !(docVal >= compVal)) return false;
          if (op === '$lt' && !(docVal < compVal)) return false;
          if (op === '$gt' && !(docVal > compVal)) return false;
          if (op === '$eq' && !(docVal === compVal)) return false;
          if (op === '$ne' && !(docVal !== compVal)) return false;
        }
        continue;
      }

      if (doc[key] !== expected) {
        return false;
      }
    }
    return true;
  }

  async insertOne(doc) {
    const clone = JSON.parse(JSON.stringify(doc));
    // Preserve dates
    if (doc.created_at) clone.created_at = new Date(doc.created_at);
    if (doc.updated_at) clone.updated_at = new Date(doc.updated_at);
    if (doc.transaction_date) clone.transaction_date = new Date(doc.transaction_date);
    if (doc.start_date) clone.start_date = new Date(doc.start_date);
    if (doc.end_date) clone.end_date = new Date(doc.end_date);
    this.docs.push(clone);
    return { insertedId: clone.id || clone._id };
  }

  async insertMany(docs) {
    for (const doc of docs) {
      await this.insertOne(doc);
    }
    return { insertedCount: docs.length };
  }

  async findOne(query) {
    const doc = this.docs.find((d) => this._match(d, query));
    return doc ? JSON.parse(JSON.stringify(doc)) : null;
  }

  find(query) {
    let result = this.docs.filter((d) => this._match(d, query)).map((d) => JSON.parse(JSON.stringify(d)));
    const cursor = {
      sort: (sortObj) => {
        const [field, dir] = Object.entries(sortObj)[0] || [];
        if (field) {
          result.sort((a, b) => {
            if (a[field] < b[field]) return dir === 1 ? -1 : 1;
            if (a[field] > b[field]) return dir === 1 ? 1 : -1;
            return 0;
          });
        }
        return cursor;
      },
      skip: (n) => {
        result = result.slice(n);
        return cursor;
      },
      limit: (n) => {
        result = result.slice(0, n);
        return cursor;
      },
      toArray: async () => result,
    };
    return cursor;
  }

  async findOneAndUpdate(filter, update, options = {}) {
    const index = this.docs.findIndex((d) => this._match(d, filter));
    if (index === -1) return { value: null };

    const doc = this.docs[index];
    if (update.$set) {
      Object.assign(doc, update.$set);
    }
    if (update.$inc) {
      for (const [key, val] of Object.entries(update.$inc)) {
        doc[key] = (doc[key] || 0) + val;
      }
    }
    return { value: JSON.parse(JSON.stringify(doc)) };
  }

  async updateMany(filter, update) {
    let count = 0;
    for (const doc of this.docs) {
      if (this._match(doc, filter)) {
        if (update.$set) Object.assign(doc, update.$set);
        count++;
      }
    }
    return { modifiedCount: count };
  }

  async deleteMany(filter) {
    const initial = this.docs.length;
    this.docs = this.docs.filter((d) => !this._match(d, filter));
    return { deletedCount: initial - this.docs.length };
  }

  async createIndex() {
    return 'index_created';
  }

  aggregate(pipeline) {
    let data = this.docs.map((d) => JSON.parse(JSON.stringify(d)));

    for (const stage of pipeline) {
      if (stage.$match) {
        data = data.filter((d) => this._match(d, stage.$match));
      }
      if (stage.$project) {
        data = data.map((d) => {
          const res = {};
          for (const [k, v] of Object.entries(stage.$project)) {
            if (typeof v === 'object' && v.$cond) {
              const cond = v.$cond;
              const isMatch = d.from_account_id === cond[0].$eq[1];
              res[k] = isMatch ? d.amount * -1 : d.amount;
            } else if (v === 1) {
              res[k] = d[k];
            } else if (typeof v === 'string' && v.startsWith('$')) {
              res[k] = d[v.slice(1)];
            }
          }
          return res;
        });
      }
      if (stage.$group) {
        const total = data.reduce((acc, cur) => acc + (cur.total || cur.amount || cur.amount_change || 0), 0);
        data = [{ _id: null, total }];
      }
    }

    return {
      toArray: async () => data,
    };
  }
}

class MockDb {
  constructor() {
    this.collections = new Map();
  }

  collection(name) {
    if (!this.collections.has(name)) {
      this.collections.set(name, new MockCollection(name));
    }
    return this.collections.get(name);
  }
}

async function runTests() {
  console.log('--- Starting BudgetMind Backend Test Suite ---');
  const mockDb = new MockDb();
  setDb(mockDb);

  try {
    // 1. User Model Tests
    console.log('\n[Test 1] User Model: Create and Find');
    const user1 = await User.create('firebase-uid-1', 'user1@example.com', '+254711000111', 'John Doe', 'KES');
    assert.ok(user1.id, 'User should have generated UUID');
    assert.equal(user1.email, 'user1@example.com');
    assert.equal(user1.preferred_currency, 'KES');

    const foundByUid = await User.findByFirebaseUid('firebase-uid-1');
    assert.ok(foundByUid, 'User should be found by Firebase UID');
    assert.equal(foundByUid.id, user1.id);

    const foundById = await User.findById(user1.id);
    assert.ok(foundById, 'User should be found by ID');
    assert.equal(foundById.full_name, 'John Doe');
    console.log('✓ User model tests passed');

    // 2. Category Model Tests
    console.log('\n[Test 2] Category Model: Defaults and Custom');
    await Category.createDefaults(user1.id);
    let categories = await Category.findByUserId(user1.id);
    assert.ok(categories.length >= 7, 'Default categories should be created');

    const customCategory = await Category.create(user1.id, 'Chama Contribution', true);
    assert.ok(customCategory.id);
    assert.equal(customCategory.custom, true);
    categories = await Category.findByUserId(user1.id);
    assert.ok(categories.some((c) => c.name === 'Chama Contribution'), 'Custom category should exist');
    console.log('✓ Category model tests passed');

    // 3. Account Model Tests & Balance Management + Summary + Multi-Line Support
    console.log('\n[Test 3] Account Model: Multiple lines of same type, Favorites & Summary');
    const mpesaLine1 = await Account.create(user1.id, 'Personal M-Pesa', 'mpesa', 5000, true);
    const mpesaLine2 = await Account.create(user1.id, 'Business M-Pesa Till', 'mpesa', 15000, false);
    const kcbBank = await Account.create(user1.id, 'KCB Salary', 'bank', 50000, false);
    const equityBank = await Account.create(user1.id, 'Equity Savings', 'bank', 25000, false);

    assert.equal(mpesaLine1.current_balance, 5000);
    assert.equal(mpesaLine2.current_balance, 15000);
    assert.equal(kcbBank.current_balance, 50000);
    assert.equal(equityBank.current_balance, 25000);

    // Verify summary endpoint calculation
    const summary = await Account.getSummaryByUserId(user1.id);
    assert.equal(summary.totalBalance, 95000, 'Total balance should sum across all funding sources');
    assert.equal(summary.sources.length, 4, 'Should contain all 4 funding sources');
    assert.equal(summary.sources[0].isFavorite, true, 'Favorite account should appear first');

    // Toggle favorite
    await Account.toggleFavorite(kcbBank.id, true);
    const updatedKcb = await Account.findById(kcbBank.id);
    assert.equal(updatedKcb.is_favorite, true, 'KCB Bank should now be marked as favorite');

    // Adjust balance
    await Account.adjustBalance(mpesaLine1.id, -1000);
    let updatedMpesa = await Account.findById(mpesaLine1.id);
    assert.equal(updatedMpesa.current_balance, 4000, 'Balance should decrease by 1000');

    await Account.adjustBalance(mpesaLine1.id, 2000);
    updatedMpesa = await Account.findById(mpesaLine1.id);
    assert.equal(updatedMpesa.current_balance, 6000, 'Balance should increase by 2000');
    console.log('✓ Account model & summary tests passed');

    // 4. Transaction Creation & Balance Recalculation
    console.log('\n[Test 4] Transactions: Expense, Income, Transfer, Recalculate');
    // Expense
    await Transaction.create({
      userId: user1.id,
      type: 'expense',
      amount: 1500,
      fromAccountId: mpesaLine1.id,
      categoryId: customCategory.id,
      merchant: 'Naivas',
      status: 'confirmed',
      transactionDate: new Date('2026-08-01'),
    });

    // Income
    await Transaction.create({
      userId: user1.id,
      type: 'income',
      amount: 10000,
      toAccountId: kcbBank.id,
      status: 'confirmed',
      transactionDate: new Date('2026-08-02'),
    });

    // Transfer
    await Transaction.create({
      userId: user1.id,
      type: 'transfer',
      amount: 3000,
      fromAccountId: kcbBank.id,
      toAccountId: mpesaLine1.id,
      status: 'confirmed',
      transactionDate: new Date('2026-08-03'),
    });

    // Test recalculateBalance on both accounts
    // M-Pesa Line 1: starting 5000 - 1500 (expense) + 3000 (transfer in) = 6500
    await Account.recalculateBalance(mpesaLine1.id);
    updatedMpesa = await Account.findById(mpesaLine1.id);
    assert.equal(updatedMpesa.current_balance, 6500, 'M-Pesa balance should be starting 5000 - 1500 + 3000 = 6500');

    // KCB: starting 50000 + 10000 (income) - 3000 (transfer out) = 57000
    await Account.recalculateBalance(kcbBank.id);
    const updatedBank = await Account.findById(kcbBank.id);
    assert.equal(updatedBank.current_balance, 57000, 'Bank balance should be starting 50000 + 10000 - 3000 = 57000');
    console.log('✓ Transaction & Balance recalculation tests passed');

    // 5. Budget Cycle: Income Updating Available Funds & Overdraft Detection
    console.log('\n[Test 5] BudgetCycle: Income Increases Available Budget & Isolation');
    const user2 = await User.create('firebase-uid-2', 'user2@example.com', '+254722000222', 'Jane Smith', 'KES');
    const user2Account = await Account.create(user2.id, 'User2 Mpesa', 'mpesa', 10000);

    const startDate = new Date('2026-09-01');
    const endDate = new Date('2026-09-30');

    const cycle1 = await BudgetCycle.create(user1.id, startDate, endDate, 50000, '25th');
    const cycle2 = await BudgetCycle.create(user2.id, startDate, endDate, 30000, '25th');

    // User 1 expense in cycle
    await Transaction.create({
      userId: user1.id,
      type: 'expense',
      amount: 4500,
      fromAccountId: mpesaLine1.id,
      status: 'confirmed',
      transactionDate: new Date('2026-09-10'),
    });

    // User 1 income in cycle (e.g. consulting gig / side hustle bonus)
    await Transaction.create({
      userId: user1.id,
      type: 'income',
      amount: 8000,
      toAccountId: kcbBank.id,
      status: 'confirmed',
      transactionDate: new Date('2026-09-11'),
    });

    // User 2 expense in cycle
    await Transaction.create({
      userId: user2.id,
      type: 'expense',
      amount: 2500,
      fromAccountId: user2Account.id,
      status: 'confirmed',
      transactionDate: new Date('2026-09-15'),
    });

    // Adjustment transaction for user 1 (should NOT count towards totalSpent or totalIncome)
    await Transaction.create({
      userId: user1.id,
      type: 'expense',
      amount: 1000,
      fromAccountId: mpesaLine1.id,
      status: 'confirmed',
      isAdjustment: true,
      transactionDate: new Date('2026-09-12'),
    });

    const user1Spent = await BudgetCycle.getTotalSpent(cycle1.id, user1.id);
    const user1Income = await BudgetCycle.getTotalIncome(cycle1.id, user1.id);
    const user2Spent = await BudgetCycle.getTotalSpent(cycle2.id, user2.id);

    assert.equal(user1Spent, 4500, 'User 1 budget spent should only reflect non-adjustment user 1 expenses');
    assert.equal(user1Income, 8000, 'User 1 budget income should capture 8000 income received during cycle');
    assert.equal(user2Spent, 2500, 'User 2 budget spent should only reflect user 2 expenses');

    // Effective budget = initial 50,000 + 8,000 income = 58,000
    const effectiveBudget = cycle1.budget_amount + user1Income;
    const remaining = effectiveBudget - user1Spent;
    assert.equal(effectiveBudget, 58000, 'Effective budget should be 50000 + 8000 = 58000');
    assert.equal(remaining, 53500, 'Remaining available budget should be 58000 - 4500 = 53500');

    console.log('✓ BudgetCycle income increase and isolation tests passed');

    console.log('\n========================================');
    console.log('🎉 ALL BACKEND TESTS PASSED SUCCESSFULLY');
    console.log('========================================\n');
  } catch (error) {
    console.error('\n❌ Backend tests failed:', error);
    process.exitCode = 1;
  } finally {
    await close();
  }
}

runTests();
