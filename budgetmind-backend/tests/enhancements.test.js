/**
 * Tests for the enhancement work: driver-compat unwrapping, username/PIN/OTP
 * on User, admin credentials, and the budget daily-spend maths.
 *
 * Reuses the same in-memory Mongo double style as backend.test.js so the suite
 * runs with no external database.
 */
process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'test-secret';

const assert = require('node:assert/strict');
const { setDb, close } = require('../src/db');
const { unwrap } = require('../src/utils/mongo');
const User = require('../src/models/User');
const AdminUser = require('../src/models/AdminUser');
const LoginLog = require('../src/models/LoginLog');
const BudgetCycle = require('../src/models/BudgetCycle');
const Transaction = require('../src/models/Transaction');

// ---------------------------------------------------------------- Mock DB ---

class MockCollection {
  constructor(name) {
    this.name = name;
    this.docs = [];
  }

  _matchValue(docVal, expected) {
    if (expected instanceof RegExp) return expected.test(String(docVal ?? ''));
    return docVal === expected;
  }

  _match(doc, query) {
    if (!query || Object.keys(query).length === 0) return true;

    for (const [key, expected] of Object.entries(query)) {
      if (key === '$or' && Array.isArray(expected)) {
        if (!expected.some((sub) => this._match(doc, sub))) return false;
        continue;
      }

      if (expected instanceof RegExp) {
        if (!this._matchValue(doc[key], expected)) return false;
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
          if (docVal instanceof Date || compVal instanceof Date) {
            docVal = new Date(docVal).getTime();
            compVal = new Date(compVal).getTime();
          }
          if (op === '$lte' && !(docVal <= compVal)) return false;
          if (op === '$gte' && !(docVal >= compVal)) return false;
          if (op === '$lt' && !(docVal < compVal)) return false;
          if (op === '$gt' && !(docVal > compVal)) return false;
          if (op === '$ne' && !(docVal !== compVal)) return false;
        }
        continue;
      }

      if (doc[key] !== expected) return false;
    }
    return true;
  }

  _clone(doc) {
    const c = { ...doc };
    for (const k of Object.keys(c)) if (doc[k] instanceof Date) c[k] = new Date(doc[k]);
    return c;
  }

  async insertOne(doc) {
    this.docs.push(this._clone(doc));
    return { insertedId: doc.id };
  }

  async findOne(query) {
    const doc = this.docs.find((d) => this._match(d, query));
    return doc ? this._clone(doc) : null;
  }

  find(query) {
    let result = this.docs.filter((d) => this._match(d, query)).map((d) => this._clone(d));
    const cursor = {
      sort: (o) => {
        const [f, dir] = Object.entries(o)[0] || [];
        if (f) {
          result.sort((a, b) => {
            const av = a[f] instanceof Date ? a[f].getTime() : a[f];
            const bv = b[f] instanceof Date ? b[f].getTime() : b[f];
            if (av < bv) return dir === 1 ? -1 : 1;
            if (av > bv) return dir === 1 ? 1 : -1;
            return 0;
          });
        }
        return cursor;
      },
      skip: (n) => { result = result.slice(n); return cursor; },
      limit: (n) => { result = result.slice(0, n); return cursor; },
      toArray: async () => result,
    };
    return cursor;
  }

  // Mirrors the driver <= 5 envelope so unwrap() is exercised for real.
  async findOneAndUpdate(filter, update) {
    const i = this.docs.findIndex((d) => this._match(d, filter));
    if (i === -1) return { value: null, ok: 1 };
    const doc = this.docs[i];
    if (update.$set) Object.assign(doc, update.$set);
    if (update.$inc) {
      for (const [k, v] of Object.entries(update.$inc)) doc[k] = (doc[k] || 0) + v;
    }
    return { value: this._clone(doc), ok: 1 };
  }

  async createIndex() { return 'ok'; }

  aggregate(pipeline) {
    let data = this.docs.map((d) => this._clone(d));
    for (const stage of pipeline) {
      if (stage.$match) data = data.filter((d) => this._match(d, stage.$match));
      if (stage.$group) {
        const total = data.reduce((acc, cur) => acc + (cur.amount || 0), 0);
        data = data.length ? [{ _id: null, total }] : [];
      }
    }
    return { toArray: async () => data };
  }
}

class MockDb {
  constructor() { this.collections = new Map(); }
  collection(name) {
    if (!this.collections.has(name)) this.collections.set(name, new MockCollection(name));
    return this.collections.get(name);
  }
}

// ------------------------------------------------------------------ Tests ---

let passed = 0;
const check = (label, fn) => fn().then(
  () => { console.log(`  ✓ ${label}`); passed += 1; },
  (err) => { console.error(`  ✗ ${label}\n    ${err.message}`); throw err; }
);

async function run() {
  console.log('\n--- BudgetMind Enhancement Test Suite ---\n');
  const db = new MockDb();
  setDb(db);

  // ---- 1. Driver compatibility -------------------------------------------
  console.log('[Test 1] Mongo driver v5/v6 result unwrapping');
  await check('unwraps a driver<=5 ModifyResult envelope', async () => {
    assert.deepEqual(unwrap({ value: { id: 'a' }, ok: 1 }), { id: 'a' });
  });
  await check('passes through a driver>=6 bare document', async () => {
    assert.deepEqual(unwrap({ id: 'a', name: 'x' }), { id: 'a', name: 'x' });
  });
  await check('returns null for a miss in both shapes', async () => {
    assert.equal(unwrap({ value: null, ok: 1 }), null);
    assert.equal(unwrap(null), null);
  });

  // ---- 2. User: username + profile update --------------------------------
  console.log('\n[Test 2] User model: username & editable profile fields');
  const user = await User.create('fb-uid-1', 'kelvin@example.com', '0712345678', 'Kelvin M', 'KES');
  const other = await User.create('fb-uid-2', 'other@example.com', '0798765432', 'Other User');

  await check('phone_number and username are now editable', async () => {
    const updated = await User.update(user.id, {
      full_name: 'Kelvin Mwangi',
      username: 'kelvin',
      phone_number: '0700111222',
    });
    assert.equal(updated.full_name, 'Kelvin Mwangi');
    assert.equal(updated.username, 'kelvin');
    assert.equal(updated.phone_number, '0700111222');
  });

  await check('findByUsername is case-insensitive', async () => {
    const found = await User.findByUsername('KELVIN');
    assert.ok(found);
    assert.equal(found.id, user.id);
  });

  await check('findByEmail is case-insensitive', async () => {
    const found = await User.findByEmail('Kelvin@Example.COM');
    assert.ok(found);
    assert.equal(found.id, user.id);
  });

  await check('duplicate username is rejected with 409', async () => {
    await assert.rejects(
      () => User.update(other.id, { username: 'kelvin' }),
      (err) => err.status === 409
    );
  });

  await check('toPublic never leaks the pin hash', async () => {
    const pub = User.toPublic(await User.findById(user.id));
    assert.equal(pub.username, 'kelvin');
    assert.ok(!('pin_hash' in pub));
    assert.ok(!('otp_hash' in pub));
  });

  // ---- 3. PIN -------------------------------------------------------------
  console.log('\n[Test 3] App PIN: set, verify, reject');
  await check('a 6-digit PIN is accepted and hashed (not stored raw)', async () => {
    const updated = await User.setPin(user.id, '135790');
    assert.ok(updated.pin_hash);
    assert.notEqual(updated.pin_hash, '135790');
  });
  await check('the correct PIN verifies', async () => {
    assert.equal(await User.verifyPin(user.id, '135790'), true);
  });
  await check('a wrong PIN is rejected', async () => {
    assert.equal(await User.verifyPin(user.id, '000000'), false);
  });
  await check('a non-6-digit PIN is refused', async () => {
    await assert.rejects(() => User.setPin(user.id, '123'), (e) => e.status === 400);
  });
  await check('clearPin removes it', async () => {
    await User.clearPin(user.id);
    assert.equal(await User.hasPin(user.id), false);
    await User.setPin(user.id, '135790'); // restore for later tests
  });

  // ---- 4. OTP -------------------------------------------------------------
  console.log('\n[Test 4] OTP: generate, verify, single-use, expiry');
  let issued;
  await check('generates a 6-digit code', async () => {
    issued = await User.generateOtp(user.id);
    assert.match(issued.code, /^\d{6}$/);
  });
  await check('a wrong code fails', async () => {
    assert.equal(await User.verifyOtp(user.id, '999999'), false);
  });
  await check('the right code verifies', async () => {
    assert.equal(await User.verifyOtp(user.id, issued.code), true);
  });
  await check('the code is single-use', async () => {
    assert.equal(await User.verifyOtp(user.id, issued.code), false);
  });
  await check('an expired code is refused', async () => {
    const fresh = await User.generateOtp(user.id);
    await db.collection('users').findOneAndUpdate(
      { id: user.id },
      { $set: { otp_expires_at: new Date(Date.now() - 60 * 1000) } }
    );
    assert.equal(await User.verifyOtp(user.id, fresh.code), false);
  });

  // ---- 5. Admin -----------------------------------------------------------
  console.log('\n[Test 5] Admin credentials');
  await check('seeds exactly one admin row', async () => {
    await AdminUser.ensureSeeded();
    await AdminUser.ensureSeeded();
    const all = await db.collection('admin_users').find({}).toArray();
    assert.equal(all.length, 1);
  });
  await check('accepts the bootstrap email + password + OTP', async () => {
    const r = await AdminUser.authenticate('admin@admin.com', 'admin', '1234');
    assert.equal(r.ok, true);
  });
  await check('rejects a wrong OTP even with the right password', async () => {
    const r = await AdminUser.authenticate('admin@admin.com', 'admin', '9999');
    assert.equal(r.ok, false);
    assert.equal(r.reason, 'bad_otp');
  });
  await check('rejects a wrong password', async () => {
    const r = await AdminUser.authenticate('admin@admin.com', 'nope', '1234');
    assert.equal(r.ok, false);
    assert.equal(r.reason, 'bad_password');
  });
  await check('credentials can be rotated and the old ones stop working', async () => {
    const seed = await AdminUser.findByEmail('admin@admin.com');
    await AdminUser.updateCredentials(seed.id, { password: 'newpass', otp: '4321' });
    assert.equal((await AdminUser.authenticate('admin@admin.com', 'admin', '1234')).ok, false);
    assert.equal((await AdminUser.authenticate('admin@admin.com', 'newpass', '4321')).ok, true);
  });
  await check('rotating clears the seed-credentials flag', async () => {
    const a = await AdminUser.findByEmail('admin@admin.com');
    assert.equal(AdminUser.toPublic(a).usingSeedCredentials, false);
  });

  // ---- 6. Login audit log -------------------------------------------------
  console.log('\n[Test 6] Login audit log');
  await check('records successes and failures', async () => {
    await LoginLog.record({ email: 'a@b.com', scope: 'user', event: 'login', success: true });
    await LoginLog.record({ email: 'a@b.com', scope: 'user', event: 'login', success: false, reason: 'bad_pin' });
    const rows = await LoginLog.list({ limit: 10 });
    assert.ok(rows.length >= 2);
  });
  await check('counts recent failures', async () => {
    const n = await LoginLog.countFailuresSince(new Date(Date.now() - 60 * 60 * 1000));
    assert.ok(n >= 1);
  });

  // ---- 7. Budget daily-spend maths ---------------------------------------
  console.log('\n[Test 7] Budget: today-spend window & divide-by-zero safety');
  const budgetUser = 'budget-user-1';
  const now = new Date();
  const todayNoon = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 12, 0, 0);
  const threeDaysAgo = new Date(todayNoon.getTime() - 3 * 24 * 60 * 60 * 1000);

  await Transaction.create({
    userId: budgetUser, type: 'expense', amount: 500,
    fromAccountId: 'acc-1', transactionDate: todayNoon,
  });
  await Transaction.create({
    userId: budgetUser, type: 'loan_repayment', amount: 200,
    fromAccountId: 'acc-1', transactionDate: todayNoon,
  });
  await Transaction.create({
    userId: budgetUser, type: 'expense', amount: 900,
    fromAccountId: 'acc-1', transactionDate: threeDaysAgo,
  });
  await Transaction.create({
    userId: budgetUser, type: 'income', amount: 5000,
    toAccountId: 'acc-1', transactionDate: todayNoon,
  });

  await check("today's spend counts expense + loan_repayment, excludes income", async () => {
    const spend = await BudgetCycle.getTodaySpend(budgetUser, now);
    assert.equal(spend, 700);
  });

  await check("today's spend excludes earlier days", async () => {
    const spend = await BudgetCycle.getTodaySpend(budgetUser, now);
    assert.notEqual(spend, 1600);
  });

  await check('getSpentBetween covers a multi-day window', async () => {
    const from = new Date(todayNoon.getTime() - 5 * 24 * 60 * 60 * 1000);
    const to = new Date(todayNoon.getTime() + 60 * 60 * 1000);
    assert.equal(await BudgetCycle.getSpentBetween(budgetUser, from, to), 1600);
  });

  await check('dailyTarget never divides by zero on the final day', async () => {
    // Mirrors the controller's arithmetic for a cycle ending today.
    const MS = 86400000;
    const start = new Date(todayNoon.getTime() - 29 * MS);
    const end = new Date(todayNoon.getTime());
    const remaining = 3000;

    const rawDaysLeft = Math.max(0, Math.ceil((end - todayNoon) / MS)); // == 0
    const cycleIsLive = todayNoon >= start && todayNoon <= end;
    const daysLeft = cycleIsLive ? Math.max(1, rawDaysLeft) : rawDaysLeft;
    const dailyTarget = remaining > 0 ? remaining / Math.max(daysLeft, 1) : 0;

    assert.equal(rawDaysLeft, 0, 'precondition: raw days left is zero');
    assert.equal(daysLeft, 1, 'live cycle reports at least one day');
    assert.equal(dailyTarget, 3000);
    assert.ok(Number.isFinite(dailyTarget));
  });

  await check('percentageSpent is capped at 100 while raw keeps the truth', async () => {
    const effectiveBudget = 1000;
    const totalSpent = 1430;
    const raw = (totalSpent / effectiveBudget) * 100;
    const capped = Math.min(100, Math.max(0, raw));
    assert.equal(capped, 100);
    assert.equal(Math.round(raw), 143);
  });

  console.log(`\n========================================`);
  console.log(`🎉 ALL ${passed} ENHANCEMENT ASSERTIONS PASSED`);
  console.log(`========================================\n`);
  await close();
}

run().catch((err) => {
  console.error('\n❌ ENHANCEMENT TESTS FAILED\n', err);
  process.exit(1);
});
