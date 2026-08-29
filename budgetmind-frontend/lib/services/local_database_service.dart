import 'dart:convert';
import 'package:flutter/foundation.dart' hide Category;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:path/path.dart';
import '../models/models.dart';

class LocalDatabaseService {
  static final LocalDatabaseService _instance = LocalDatabaseService._internal();
  sqflite.Database? _database;

  factory LocalDatabaseService() => _instance;

  LocalDatabaseService._internal();

  Future<sqflite.Database?> get database async {
    if (kIsWeb) return null;
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<sqflite.Database> _initDatabase() async {
    String path = join(await sqflite.getDatabasesPath(), 'budgetmind_offline.db');
    return await sqflite.openDatabase(
      path,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(sqflite.Database db, int version) async {
    await db.execute('''
      CREATE TABLE accounts (
        id TEXT PRIMARY KEY,
        userId TEXT,
        name TEXT,
        type TEXT,
        startingBalance REAL,
        currentBalance REAL,
        isFavorite INTEGER DEFAULT 0,
        isActive INTEGER DEFAULT 1,
        createdAt TEXT,
        updatedAt TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        userId TEXT,
        type TEXT,
        amount REAL,
        fromAccountId TEXT,
        toAccountId TEXT,
        categoryId TEXT,
        categoryName TEXT,
        mindsetTagId TEXT,
        mindsetName TEXT,
        merchant TEXT,
        description TEXT,
        transactionDate TEXT,
        status TEXT,
        createdAt TEXT,
        updatedAt TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        userId TEXT,
        name TEXT,
        custom INTEGER DEFAULT 0,
        createdAt TEXT,
        updatedAt TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE budget_cycles (
        id TEXT PRIMARY KEY,
        userId TEXT,
        startDate TEXT,
        endDate TEXT,
        budgetAmount REAL,
        paydayRule TEXT,
        status TEXT,
        totalSpent REAL,
        totalIncome REAL,
        remaining REAL,
        daysTotal INTEGER,
        daysLeft INTEGER,
        dailyTarget REAL,
        createdAt TEXT,
        updatedAt TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_queue (
        id TEXT PRIMARY KEY,
        action TEXT,
        endpoint TEXT,
        method TEXT,
        payload TEXT,
        retryCount INTEGER DEFAULT 0,
        createdAt TEXT
      )
    ''');
  }

  Future<void> _onUpgrade(sqflite.Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('DROP TABLE IF EXISTS accounts');
      await db.execute('DROP TABLE IF EXISTS transactions');
      await db.execute('DROP TABLE IF EXISTS categories');
      await db.execute('DROP TABLE IF EXISTS budget_cycles');
      await db.execute('DROP TABLE IF EXISTS sync_queue');
      await _onCreate(db, newVersion);
    }
  }

  // --- Sync Mutation Queue ---

  Future<void> enqueueMutation({
    required String id,
    required String action,
    required String endpoint,
    required String method,
    required Map<String, dynamic> payload,
  }) async {
    if (kIsWeb) return;
    final db = await database;
    if (db == null) return;

    await db.insert(
      'sync_queue',
      {
        'id': id,
        'action': action,
        'endpoint': endpoint,
        'method': method,
        'payload': jsonEncode(payload),
        'retryCount': 0,
        'createdAt': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getPendingMutations() async {
    if (kIsWeb) return [];
    final db = await database;
    if (db == null) return [];
    return await db.query('sync_queue', orderBy: 'createdAt ASC');
  }

  Future<void> removeMutation(String id) async {
    if (kIsWeb) return;
    final db = await database;
    if (db == null) return;
    await db.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
  }

  // --- Accounts ---

  Future<void> cacheAccounts(List<Account> accounts) async {
    if (kIsWeb) return;
    final db = await database;
    if (db == null) return;
    sqflite.Batch batch = db.batch();

    batch.delete('accounts');

    for (var account in accounts) {
      batch.insert(
        'accounts',
        {
          'id': account.id,
          'userId': account.userId,
          'name': account.name,
          'type': account.type,
          'startingBalance': account.startingBalance,
          'currentBalance': account.currentBalance,
          'isFavorite': account.isFavorite ? 1 : 0,
          'isActive': account.isActive ? 1 : 0,
          'createdAt': account.createdAt.toIso8601String(),
          'updatedAt': account.updatedAt.toIso8601String(),
        },
        conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
      );
    }

    await batch.commit(noResult: true);
  }

  Future<List<Account>> getCachedAccounts() async {
    if (kIsWeb) return [];
    final db = await database;
    if (db == null) return [];
    final List<Map<String, dynamic>> maps = await db.query('accounts', orderBy: 'isFavorite DESC, name ASC');

    return List.generate(maps.length, (i) {
      return Account(
        id: maps[i]['id'],
        userId: maps[i]['userId'] ?? '',
        name: maps[i]['name'],
        type: maps[i]['type'],
        startingBalance: (maps[i]['startingBalance'] ?? 0).toDouble(),
        currentBalance: (maps[i]['currentBalance'] ?? 0).toDouble(),
        isFavorite: maps[i]['isFavorite'] == 1,
        isActive: maps[i]['isActive'] == 1,
        createdAt: DateTime.parse(maps[i]['createdAt']),
        updatedAt: DateTime.parse(maps[i]['updatedAt']),
      );
    });
  }

  // --- Transactions ---

  Future<void> cacheTransactions(List<Transaction> transactions) async {
    if (kIsWeb) return;
    final db = await database;
    if (db == null) return;
    sqflite.Batch batch = db.batch();

    batch.delete('transactions');

    for (var tx in transactions) {
      batch.insert(
        'transactions',
        {
          'id': tx.id,
          'userId': tx.userId,
          'type': tx.type,
          'amount': tx.amount,
          'fromAccountId': tx.fromAccountId,
          'toAccountId': tx.toAccountId,
          'categoryId': tx.categoryId,
          'categoryName': tx.categoryName,
          'mindsetTagId': tx.mindsetTagId,
          'mindsetName': tx.mindsetName,
          'merchant': tx.merchant,
          'description': tx.description,
          'transactionDate': tx.transactionDate.toIso8601String(),
          'status': tx.status,
          'createdAt': tx.createdAt.toIso8601String(),
          'updatedAt': tx.updatedAt.toIso8601String(),
        },
        conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
      );
    }

    await batch.commit(noResult: true);
  }

  Future<List<Transaction>> getCachedTransactions() async {
    if (kIsWeb) return [];
    final db = await database;
    if (db == null) return [];
    final List<Map<String, dynamic>> maps = await db.query('transactions', orderBy: 'transactionDate DESC');

    return List.generate(maps.length, (i) {
      return Transaction(
        id: maps[i]['id'],
        userId: maps[i]['userId'] ?? '',
        type: maps[i]['type'],
        amount: (maps[i]['amount'] ?? 0).toDouble(),
        fromAccountId: maps[i]['fromAccountId'],
        toAccountId: maps[i]['toAccountId'],
        categoryId: maps[i]['categoryId'],
        categoryName: maps[i]['categoryName'],
        mindsetTagId: maps[i]['mindsetTagId'],
        mindsetName: maps[i]['mindsetName'],
        merchant: maps[i]['merchant'],
        description: maps[i]['description'],
        transactionDate: DateTime.parse(maps[i]['transactionDate']),
        status: maps[i]['status'] ?? 'confirmed',
        createdAt: DateTime.parse(maps[i]['createdAt']),
        updatedAt: DateTime.parse(maps[i]['updatedAt']),
      );
    });
  }

  // --- Categories ---

  Future<void> cacheCategories(List<Category> categories) async {
    if (kIsWeb) return;
    final db = await database;
    if (db == null) return;
    sqflite.Batch batch = db.batch();

    batch.delete('categories');

    for (var cat in categories) {
      batch.insert(
        'categories',
        {
          'id': cat.id,
          'userId': cat.userId,
          'name': cat.name,
          'custom': cat.custom ? 1 : 0,
          'createdAt': cat.createdAt.toIso8601String(),
          'updatedAt': cat.updatedAt.toIso8601String(),
        },
        conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
      );
    }

    await batch.commit(noResult: true);
  }

  Future<List<Category>> getCachedCategories() async {
    if (kIsWeb) return [];
    final db = await database;
    if (db == null) return [];
    final List<Map<String, dynamic>> maps = await db.query('categories', orderBy: 'name ASC');

    return List.generate(maps.length, (i) {
      return Category(
        id: maps[i]['id'],
        userId: maps[i]['userId'] ?? '',
        name: maps[i]['name'],
        custom: maps[i]['custom'] == 1,
        createdAt: DateTime.parse(maps[i]['createdAt']),
        updatedAt: DateTime.parse(maps[i]['updatedAt']),
      );
    });
  }

  // --- Budget Cycles ---

  Future<void> cacheCurrentBudgetCycle(BudgetCycle cycle) async {
    if (kIsWeb) return;
    final db = await database;
    if (db == null) return;

    await db.insert(
      'budget_cycles',
      {
        'id': cycle.id,
        'userId': cycle.userId,
        'startDate': cycle.startDate.toIso8601String(),
        'endDate': cycle.endDate.toIso8601String(),
        'budgetAmount': cycle.budgetAmount,
        'paydayRule': cycle.paydayRule,
        'status': cycle.status,
        'totalSpent': cycle.totalSpent,
        'totalIncome': cycle.totalIncome,
        'remaining': cycle.remaining,
        'daysTotal': cycle.daysTotal,
        'daysLeft': cycle.daysLeft,
        'dailyTarget': cycle.dailyTarget,
        'createdAt': cycle.createdAt.toIso8601String(),
        'updatedAt': cycle.updatedAt.toIso8601String(),
      },
      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
    );
  }

  Future<BudgetCycle?> getCachedCurrentBudgetCycle() async {
    if (kIsWeb) return null;
    final db = await database;
    if (db == null) return null;

    final List<Map<String, dynamic>> maps = await db.query(
      'budget_cycles',
      where: 'status = ?',
      whereArgs: ['active'],
      limit: 1,
    );

    if (maps.isEmpty) return null;
    final map = maps.first;

    return BudgetCycle(
      id: map['id'],
      userId: map['userId'] ?? '',
      startDate: DateTime.parse(map['startDate']),
      endDate: DateTime.parse(map['endDate']),
      budgetAmount: (map['budgetAmount'] ?? 0).toDouble(),
      paydayRule: map['paydayRule'] ?? '',
      status: map['status'] ?? 'active',
      totalSpent: (map['totalSpent'] ?? 0).toDouble(),
      totalIncome: (map['totalIncome'] ?? 0).toDouble(),
      remaining: (map['remaining'] ?? 0).toDouble(),
      daysTotal: (map['daysTotal'] ?? 0).toInt(),
      daysLeft: (map['daysLeft'] ?? 0).toInt(),
      dailyTarget: (map['dailyTarget'] ?? 0).toDouble(),
      createdAt: DateTime.parse(map['createdAt']),
      updatedAt: DateTime.parse(map['updatedAt']),
    );
  }
}