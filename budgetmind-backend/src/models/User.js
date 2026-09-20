const { getDb } = require('../db');
const { v4: uuidv4 } = require('uuid');
const bcrypt = require('bcryptjs');
const { unwrap, caseInsensitiveExact } = require('../utils/mongo');

const PIN_SALT_ROUNDS = 10;
const OTP_TTL_MINUTES = 10;

class User {
  static async create(
    firebaseUid,
    email,
    phoneNumber,
    fullName,
    preferredCurrency = 'KES',
    username = null
  ) {
    const db = await getDb();
    const user = {
      id: uuidv4(),
      firebase_uid: firebaseUid,
      email,
      username: username || null,
      phone_number: phoneNumber,
      full_name: fullName,
      preferred_currency: preferredCurrency,
      pin_hash: null,
      pin_set_at: null,
      otp_hash: null,
      otp_expires_at: null,
      biometric_enabled: false,
      created_at: new Date(),
      updated_at: new Date(),
    };
    await db.collection('users').insertOne(user);
    return user;
  }

  static async findByFirebaseUid(firebaseUid) {
    const db = await getDb();
    return db.collection('users').findOne({ firebase_uid: firebaseUid });
  }

  /**
   * Accepts either our own uuid `id` or a Mongo `_id` string, so callers that
   * only hold one of the two still resolve.
   */
  static async findById(userId) {
    if (!userId) return null;
    const db = await getDb();

    const byAppId = await db.collection('users').findOne({ id: String(userId) });
    if (byAppId) return byAppId;

    // Fall back to ObjectId lookup for records created outside the app layer.
    try {
      const { ObjectId } = require('mongodb');
      if (ObjectId.isValid(String(userId))) {
        return await db.collection('users').findOne({ _id: new ObjectId(String(userId)) });
      }
    } catch (_) {
      /* driver not available in test doubles - ignore */
    }

    return null;
  }

  static async findByEmail(email) {
    if (!email) return null;
    const db = await getDb();
    return db.collection('users').findOne({ email: caseInsensitiveExact(email) });
  }

  static async findByUsername(username) {
    if (!username) return null;
    const db = await getDb();
    return db.collection('users').findOne({ username: caseInsensitiveExact(username) });
  }

  static async update(userId, data) {
    const allowedFields = [
      'full_name',
      'username',
      'phone_number',
      'email',
      'preferred_currency',
      'biometric_enabled',
    ];
    const updateFields = {};

    for (const [key, value] of Object.entries(data)) {
      if (allowedFields.includes(key) && value !== undefined) {
        updateFields[key] = value;
      }
    }

    if (Object.keys(updateFields).length === 0) {
      return this.findById(userId);
    }

    // Normalise + guard uniqueness on the two fields that must stay unique.
    if (typeof updateFields.username === 'string') {
      updateFields.username = updateFields.username.trim().toLowerCase() || null;
      if (updateFields.username) {
        const clash = await this.findByUsername(updateFields.username);
        if (clash && clash.id !== userId) {
          const err = new Error('That username is already taken');
          err.status = 409;
          throw err;
        }
      }
    }

    if (typeof updateFields.email === 'string') {
      updateFields.email = updateFields.email.trim().toLowerCase();
      const clash = await this.findByEmail(updateFields.email);
      if (clash && clash.id !== userId) {
        const err = new Error('That email is already in use');
        err.status = 409;
        throw err;
      }
    }

    updateFields.updated_at = new Date();

    const db = await getDb();
    const result = await db.collection('users').findOneAndUpdate(
      { id: userId },
      { $set: updateFields },
      { returnDocument: 'after' }
    );

    return unwrap(result);
  }

  // ---------------------------------------------------------------- PIN ----

  static async setPin(userId, pin) {
    if (!/^\d{6}$/.test(String(pin || ''))) {
      const err = new Error('PIN must be exactly 6 digits');
      err.status = 400;
      throw err;
    }

    const pinHash = await bcrypt.hash(String(pin), PIN_SALT_ROUNDS);
    const db = await getDb();
    const result = await db.collection('users').findOneAndUpdate(
      { id: userId },
      {
        $set: {
          pin_hash: pinHash,
          pin_set_at: new Date(),
          updated_at: new Date(),
        },
      },
      { returnDocument: 'after' }
    );

    return unwrap(result);
  }

  static async verifyPin(userId, pin) {
    const user = await this.findById(userId);
    if (!user || !user.pin_hash) return false;
    return bcrypt.compare(String(pin || ''), user.pin_hash);
  }

  static async hasPin(userId) {
    const user = await this.findById(userId);
    return Boolean(user && user.pin_hash);
  }

  static async clearPin(userId) {
    const db = await getDb();
    const result = await db.collection('users').findOneAndUpdate(
      { id: userId },
      { $set: { pin_hash: null, pin_set_at: null, updated_at: new Date() } },
      { returnDocument: 'after' }
    );
    return unwrap(result);
  }

  // ---------------------------------------------------------------- OTP ----

  /**
   * Generates a 6-digit OTP, stores only its hash, and returns the plaintext
   * so the caller can deliver it. Expires after OTP_TTL_MINUTES.
   */
  static async generateOtp(userId) {
    const code = String(Math.floor(100000 + Math.random() * 900000));
    const otpHash = await bcrypt.hash(code, PIN_SALT_ROUNDS);
    const expiresAt = new Date(Date.now() + OTP_TTL_MINUTES * 60 * 1000);

    const db = await getDb();
    await db.collection('users').findOneAndUpdate(
      { id: userId },
      {
        $set: {
          otp_hash: otpHash,
          otp_expires_at: expiresAt,
          updated_at: new Date(),
        },
      },
      { returnDocument: 'after' }
    );

    return { code, expiresAt, ttlMinutes: OTP_TTL_MINUTES };
  }

  static async verifyOtp(userId, code) {
    const user = await this.findById(userId);
    if (!user || !user.otp_hash || !user.otp_expires_at) return false;

    if (new Date(user.otp_expires_at).getTime() < Date.now()) {
      await this.clearOtp(userId);
      return false;
    }

    const ok = await bcrypt.compare(String(code || ''), user.otp_hash);
    if (ok) await this.clearOtp(userId);
    return ok;
  }

  static async clearOtp(userId) {
    const db = await getDb();
    await db.collection('users').findOneAndUpdate(
      { id: userId },
      { $set: { otp_hash: null, otp_expires_at: null, updated_at: new Date() } },
      { returnDocument: 'after' }
    );
  }

  // ------------------------------------------------------------ Shaping ----

  /** Public-safe projection - never leaks pin/otp hashes to a client. */
  static toPublic(user) {
    if (!user) return null;
    return {
      id: user.id,
      email: user.email,
      username: user.username || null,
      fullName: user.full_name,
      phoneNumber: user.phone_number,
      preferredCurrency: user.preferred_currency,
      hasPin: Boolean(user.pin_hash),
      biometricEnabled: Boolean(user.biometric_enabled),
      createdAt: user.created_at,
    };
  }
}

module.exports = User;
