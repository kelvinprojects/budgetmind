const { MongoClient } = require('mongodb');
require('dotenv').config();

let client = null;
let database = null;
let indexesInitialized = false;

function sanitizeMongoUri(rawUri) {
  if (!rawUri) return rawUri;
  try {
    const match = rawUri.match(/(mongodb(?:\+srv)?:\/\/)(.*?):(.*?)@(.*)$/);
    if (match) {
      const scheme = match[1];
      const username = encodeURIComponent(decodeURIComponent(match[2]));
      const password = encodeURIComponent(decodeURIComponent(match[3]));
      const hostAndParams = match[4];
      return `${scheme}${username}:${password}@${hostAndParams}`;
    }
  } catch (e) {
    console.warn('URI sanitization note:', e.message);
  }
  return rawUri;
}

async function initIndexes(db) {
  if (indexesInitialized || !db || !db.collection) return;
  try {
    // Users
    await db.collection('users').createIndex({ firebase_uid: 1 }, { unique: true });
    await db.collection('users').createIndex({ email: 1 }, { unique: true });
    await db.collection('users').createIndex({ id: 1 }, { unique: true });

    // Accounts
    await db.collection('accounts').createIndex({ id: 1 }, { unique: true });
    await db.collection('accounts').createIndex({ user_id: 1 });

    // Transactions
    await db.collection('transactions').createIndex({ id: 1 }, { unique: true });
    await db.collection('transactions').createIndex({ user_id: 1, transaction_date: -1 });
    await db.collection('transactions').createIndex({ from_account_id: 1 });
    await db.collection('transactions').createIndex({ to_account_id: 1 });

    // Budget Cycles
    await db.collection('budget_cycles').createIndex({ id: 1 }, { unique: true });
    await db.collection('budget_cycles').createIndex({ user_id: 1, start_date: 1, end_date: 1 });

    // Categories
    await db.collection('categories').createIndex({ id: 1 }, { unique: true });
    await db.collection('categories').createIndex({ user_id: 1 });

    // Username is optional, so the unique index must be sparse to allow
    // many users with no username at all.
    await db.collection('users').createIndex(
      { username: 1 },
      { unique: true, sparse: true }
    );

    // Admin users
    await db.collection('admin_users').createIndex({ id: 1 }, { unique: true });
    await db.collection('admin_users').createIndex({ email: 1 }, { unique: true });

    // Login audit log - newest first, plus a TTL so it self-prunes after 90 days
    await db.collection('login_logs').createIndex({ id: 1 }, { unique: true });
    await db.collection('login_logs').createIndex({ created_at: -1 });
    await db.collection('login_logs').createIndex({ scope: 1, created_at: -1 });
    await db.collection('login_logs').createIndex(
      { created_at: 1 },
      { expireAfterSeconds: 90 * 24 * 60 * 60 }
    );

    indexesInitialized = true;
  } catch (err) {
    console.warn('Index creation warning:', err.message);
  }
}

async function getDb() {
  if (!database) {
    const rawUri = process.env.DATABASE_URL || 'mongodb://localhost:27017/budgetmind';
    const uri = sanitizeMongoUri(rawUri);

    if (!client) {
      client = new MongoClient(uri, {
        useNewUrlParser: true,
        useUnifiedTopology: true,
        serverSelectionTimeoutMS: 10000,
      });
    }
    await client.connect();
    database = client.db(process.env.DB_NAME || 'budgetmind');
    await initIndexes(database);
  }
  return database;
}

function setDb(customDb) {
  database = customDb;
}

async function close() {
  if (client && client.topology) {
    await client.close();
  }
  database = null;
  client = null;
  indexesInitialized = false;
}

module.exports = {
  getClient: () => client,
  getDb,
  setDb,
  initIndexes,
  close,
  sanitizeMongoUri,
};
