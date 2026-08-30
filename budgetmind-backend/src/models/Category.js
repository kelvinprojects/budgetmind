const { getDb } = require('../db');
const { v4: uuidv4 } = require('uuid');

class Category {
  static DEFAULT_CATEGORIES = [
    'Food',
    'Transport',
    'Shopping',
    'Rent',
    'Bills',
    'Fuel',
    'Entertainment',
    'Healthcare',
    'Education',
    'Investments',
    'Savings',
    'Charity',
    'Miscellaneous',
  ];

  static async createDefaults(userId) {
    const categories = [];
    for (const name of this.DEFAULT_CATEGORIES) {
      const result = await this.create(userId, name, false);
      categories.push(result);
    }
    return categories;
  }

  static async create(userId, name, custom = false) {
    const db = await getDb();
    const category = {
      id: uuidv4(),
      user_id: userId,
      name,
      custom,
      created_at: new Date(),
      updated_at: new Date(),
    };
    await db.collection('categories').insertOne(category);
    return category;
  }

  static async findByUserId(userId) {
    const db = await getDb();
    return db.collection('categories')
      .find({ user_id: userId })
      .sort({ name: 1 })
      .toArray();
  }

  static async findById(categoryId) {
    const db = await getDb();
    return db.collection('categories').findOne({ id: categoryId });
  }

  static async update(categoryId, userId, name) {
    const db = await getDb();
    const result = await db.collection('categories').findOneAndUpdate(
      { id: categoryId, user_id: userId },
      {
        $set: {
          name,
          updated_at: new Date(),
        },
      },
      { returnDocument: 'after' }
    );
    return result.value;
  }

  static async delete(categoryId, userId) {
    const db = await getDb();
    const result = await db.collection('categories').deleteOne({
      id: categoryId,
      user_id: userId,
    });
    return result.deletedCount > 0;
  }
}

module.exports = Category;
