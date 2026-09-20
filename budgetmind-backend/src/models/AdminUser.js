const { getDb } = require('../db');
const { v4: uuidv4 } = require('uuid');
const bcrypt = require('bcryptjs');
const { unwrap, caseInsensitiveExact } = require('../utils/mongo');

const SALT_ROUNDS = 10;

/**
 * Admin credentials live in the `admin_users` collection and are editable at
 * runtime from the admin Settings tab.
 *
 * The seed values come from the environment so a deployment can lock them down
 * without a code change; the defaults match the spec'd bootstrap credentials.
 */
const SEED_EMAIL = (process.env.ADMIN_SEED_EMAIL || 'admin@admin.com').toLowerCase();
const SEED_PASSWORD = process.env.ADMIN_SEED_PASSWORD || 'admin';
const SEED_OTP = process.env.ADMIN_SEED_OTP || '1234';

class AdminUser {
  /** Creates the bootstrap admin row once, then never again. */
  static async ensureSeeded() {
    const db = await getDb();
    const existing = await db.collection('admin_users').findOne({});
    if (existing) return existing;

    const admin = {
      id: uuidv4(),
      email: SEED_EMAIL,
      password_hash: await bcrypt.hash(SEED_PASSWORD, SALT_ROUNDS),
      otp_hash: await bcrypt.hash(SEED_OTP, SALT_ROUNDS),
      role: 'superadmin',
      is_seed_credentials: true,
      last_login_at: null,
      created_at: new Date(),
      updated_at: new Date(),
    };

    await db.collection('admin_users').insertOne(admin);
    return admin;
  }

  static async findByEmail(email) {
    if (!email) return null;
    const db = await getDb();
    return db.collection('admin_users').findOne({ email: caseInsensitiveExact(email) });
  }

  static async findById(adminId) {
    const db = await getDb();
    return db.collection('admin_users').findOne({ id: adminId });
  }

  /** Returns the admin document when email + password + OTP all check out. */
  static async authenticate(email, password, otp) {
    await this.ensureSeeded();

    const admin = await this.findByEmail(email);
    if (!admin) return { ok: false, reason: 'not_found' };

    const passwordOk = await bcrypt.compare(String(password || ''), admin.password_hash);
    if (!passwordOk) return { ok: false, reason: 'bad_password' };

    const otpOk = await bcrypt.compare(String(otp || ''), admin.otp_hash);
    if (!otpOk) return { ok: false, reason: 'bad_otp' };

    return { ok: true, admin };
  }

  static async touchLogin(adminId) {
    const db = await getDb();
    const result = await db.collection('admin_users').findOneAndUpdate(
      { id: adminId },
      { $set: { last_login_at: new Date(), updated_at: new Date() } },
      { returnDocument: 'after' }
    );
    return unwrap(result);
  }

  /** Updates any combination of email / password / OTP. */
  static async updateCredentials(adminId, { email, password, otp }) {
    const updateFields = { updated_at: new Date() };

    if (email) {
      const normalised = String(email).trim().toLowerCase();
      const clash = await this.findByEmail(normalised);
      if (clash && clash.id !== adminId) {
        const err = new Error('Another admin already uses that email');
        err.status = 409;
        throw err;
      }
      updateFields.email = normalised;
    }

    if (password) {
      if (String(password).length < 4) {
        const err = new Error('Admin password must be at least 4 characters');
        err.status = 400;
        throw err;
      }
      updateFields.password_hash = await bcrypt.hash(String(password), SALT_ROUNDS);
    }

    if (otp) {
      if (!/^\d{4,8}$/.test(String(otp))) {
        const err = new Error('Admin OTP must be 4-8 digits');
        err.status = 400;
        throw err;
      }
      updateFields.otp_hash = await bcrypt.hash(String(otp), SALT_ROUNDS);
    }

    // Once any credential is rotated the row is no longer bootstrap defaults.
    if (updateFields.password_hash || updateFields.otp_hash || updateFields.email) {
      updateFields.is_seed_credentials = false;
    }

    const db = await getDb();
    const result = await db.collection('admin_users').findOneAndUpdate(
      { id: adminId },
      { $set: updateFields },
      { returnDocument: 'after' }
    );

    return unwrap(result);
  }

  static toPublic(admin) {
    if (!admin) return null;
    return {
      id: admin.id,
      email: admin.email,
      role: admin.role || 'admin',
      usingSeedCredentials: Boolean(admin.is_seed_credentials),
      lastLoginAt: admin.last_login_at,
      createdAt: admin.created_at,
    };
  }
}

module.exports = AdminUser;
