const { getDb } = require('../db');
const { v4: uuidv4 } = require('uuid');

class User {
  static async create(firebaseUid, email, phoneNumber, fullName, preferredCurrency = 'KES') {
    const db = await getDb();
    const user = {
      id: uuidv4(),
      firebase_uid: firebaseUid,
      email,
      phone_number: phoneNumber,
      full_name: fullName,
      preferred_currency: preferredCurrency,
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

  static async findById(userId) {
    const db = await getDb();
    return db.collection('users').findOne({ id: userId });
  }

  static async update(userId, data) {
    const allowedFields = ['full_name', 'preferred_currency'];
    const updateFields = {};

    for (const [key, value] of Object.entries(data)) {
      if (allowedFields.includes(key) && value !== undefined) {
        updateFields[key] = value;
      }
    }

    if (Object.keys(updateFields).length === 0) {
      return this.findById(userId);
    }

    updateFields.updated_at = new Date();

    const db = await getDb();
    const result = await db.collection('users').findOneAndUpdate(
      { id: userId },
      { $set: updateFields },
      { returnDocument: 'after' }
    );

    return result.value;
  }
}

module.exports = User;
