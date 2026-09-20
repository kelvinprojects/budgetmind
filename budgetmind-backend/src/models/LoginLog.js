const { getDb } = require('../db');
const { v4: uuidv4 } = require('uuid');

/**
 * Append-only audit trail of authentication attempts, surfaced in the admin
 * Reports tab. Never stores credentials - only the identifier that was tried.
 */
class LoginLog {
  static async record({
    userId = null,
    email = null,
    scope = 'user', // 'user' | 'admin'
    event = 'login', // 'login' | 'register' | 'pin_verify' | 'otp_verify'
    success = true,
    reason = null,
    ip = null,
    userAgent = null,
  }) {
    try {
      const db = await getDb();
      const entry = {
        id: uuidv4(),
        user_id: userId,
        email: email ? String(email).toLowerCase() : null,
        scope,
        event,
        success: Boolean(success),
        reason,
        ip,
        user_agent: userAgent ? String(userAgent).slice(0, 300) : null,
        created_at: new Date(),
      };
      await db.collection('login_logs').insertOne(entry);
      return entry;
    } catch (err) {
      // Audit logging must never break the request it is observing.
      console.warn('Login log warning:', err.message);
      return null;
    }
  }

  static async list({ limit = 100, offset = 0, scope = null } = {}) {
    const db = await getDb();
    const filter = scope ? { scope } : {};
    return db
      .collection('login_logs')
      .find(filter)
      .sort({ created_at: -1 })
      .skip(offset)
      .limit(limit)
      .toArray();
  }

  static async countFailuresSince(since) {
    const db = await getDb();
    const rows = await db
      .collection('login_logs')
      .find({ success: false, created_at: { $gte: new Date(since) } })
      .toArray();
    return rows.length;
  }
}

module.exports = LoginLog;
