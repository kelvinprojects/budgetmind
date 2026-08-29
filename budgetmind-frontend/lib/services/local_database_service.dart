import 'package:flutter/foundation.dart';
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
      version: 1,
      onCreate: _onCreate,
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
        isActive INTEGER,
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
        mindsetTagId TEXT,
        merchant TEXT,
        description TEXT,
        transactionDate TEXT,
        status TEXT,
        createdAt TEXT,
        updatedAt TEXT
      )
    ''');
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
    final List<Map<String, dynamic>> maps = await db.query('accounts');

    return List.generate(maps.length, (i) {
      return Account(
        id: maps[i]['id'],
        userId: maps[i]['userId'],
        name: maps[i]['name'],
        type: maps[i]['type'],
        startingBalance: maps[i]['startingBalance'],
        currentBalance: maps[i]['currentBalance'],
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
          'mindsetTagId': tx.mindsetTagId,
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
    final List<Map<String, dynamic>> maps = await db.query('transactions');

    return List.generate(maps.length, (i) {
      return Transaction(
        id: maps[i]['id'],
        userId: maps[i]['userId'],
        type: maps[i]['type'],
        amount: maps[i]['amount'],
        fromAccountId: maps[i]['fromAccountId'],
        toAccountId: maps[i]['toAccountId'],
        categoryId: maps[i]['categoryId'],
        mindsetTagId: maps[i]['mindsetTagId'],
        merchant: maps[i]['merchant'],
        description: maps[i]['description'],
        transactionDate: DateTime.parse(maps[i]['transactionDate']),
        status: maps[i]['status'] ?? 'confirmed',
        createdAt: DateTime.parse(maps[i]['createdAt']),
        updatedAt: DateTime.parse(maps[i]['updatedAt']),
      );
    });
  }
}