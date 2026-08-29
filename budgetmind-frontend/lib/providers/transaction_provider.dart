import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/local_database_service.dart';
import '../services/sync_service.dart';

class TransactionProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();
  final LocalDatabaseService _localDb = LocalDatabaseService();
  
  List<Transaction> _transactions = [];
  bool _isLoading = false;
  String? _error;

  // Getters
  List<Transaction> get transactions => _transactions;
  bool get isLoading => _isLoading;
  String? get error => _error;

  double get totalExpenses => _transactions
      .where((t) => t.type == 'expense' && t.isConfirmed)
      .fold(0, (sum, t) => sum + t.amount);

  double get totalIncome => _transactions
      .where((t) => t.type == 'income' && t.isConfirmed)
      .fold(0, (sum, t) => sum + t.amount);

  double get totalTransfers => _transactions
      .where((t) => t.type == 'transfer' && t.isConfirmed)
      .fold(0, (sum, t) => sum + t.amount);

  Future<Map<String, dynamic>> createTransaction({
    required String type,
    required double amount,
    String? fromAccountId,
    String? toAccountId,
    String? categoryId,
    String? mindsetTagId,
    String? merchant,
    String? description,
    DateTime? transactionDate,
    bool confirmOverdraft = false,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      try {
        final transaction = await _apiService.createTransaction(
          type: type,
          amount: amount,
          fromAccountId: fromAccountId,
          toAccountId: toAccountId,
          categoryId: categoryId,
          mindsetTagId: mindsetTagId,
          merchant: merchant,
          description: description,
          transactionDate: transactionDate,
          confirmOverdraft: confirmOverdraft,
        );

        _transactions.insert(0, transaction);
        await _localDb.cacheTransactions(_transactions);
        notifyListeners();
        return {'success': true, 'transaction': transaction};
      } on DioException catch (e) {
        if (e.response?.statusCode == 409 && e.response?.data != null) {
          final data = e.response!.data;
          if (data is Map && data['requiresConfirmation'] == true) {
            return {
              'success': false,
              'requiresConfirmation': true,
              'overBy': (data['overBy'] ?? 0).toDouble(),
              'message': data['message'] ?? 'Transaction exceeds your current budget.',
            };
          }
        }

        // If network connectivity error, queue for offline sync
        if (e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.connectionError ||
            e.error.toString().contains('SocketException')) {
          return await _createOfflineTransaction(
            type: type,
            amount: amount,
            fromAccountId: fromAccountId,
            toAccountId: toAccountId,
            categoryId: categoryId,
            merchant: merchant,
            description: description,
            transactionDate: transactionDate,
            confirmOverdraft: confirmOverdraft,
          );
        }

        final err = e.response?.data is Map
            ? (e.response?.data['error'] ?? e.message)
            : e.message;
        _error = 'Failed to create transaction: $err';
        notifyListeners();
        return {'success': false, 'error': _error};
      } catch (networkError) {
        return await _createOfflineTransaction(
          type: type,
          amount: amount,
          fromAccountId: fromAccountId,
          toAccountId: toAccountId,
          categoryId: categoryId,
          merchant: merchant,
          description: description,
          transactionDate: transactionDate,
          confirmOverdraft: confirmOverdraft,
        );
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> _createOfflineTransaction({
    required String type,
    required double amount,
    String? fromAccountId,
    String? toAccountId,
    String? categoryId,
    String? merchant,
    String? description,
    DateTime? transactionDate,
    bool confirmOverdraft = false,
  }) async {
    final offlineId = const Uuid().v4();
    final localTx = Transaction(
      id: offlineId,
      userId: 'offline',
      type: type,
      amount: amount,
      fromAccountId: fromAccountId,
      toAccountId: toAccountId,
      categoryId: categoryId,
      merchant: merchant,
      description: description,
      status: 'confirmed',
      transactionDate: transactionDate ?? DateTime.now(),
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    _transactions.insert(0, localTx);
    await _localDb.cacheTransactions(_transactions);
    await _localDb.enqueueMutation(
      id: offlineId,
      action: 'create_transaction',
      endpoint: '/transactions',
      method: 'POST',
      payload: {
        'type': type,
        'amount': amount,
        'fromAccountId': fromAccountId,
        'toAccountId': toAccountId,
        'categoryId': categoryId,
        'merchant': merchant,
        'description': description,
        'transactionDate': (transactionDate ?? DateTime.now()).toIso8601String(),
        'confirmOverdraft': confirmOverdraft,
      },
    );
    await SyncService().updatePendingCount();
    notifyListeners();
    return {'success': true, 'transaction': localTx, 'offline': true};
  }

  Future<void> fetchTransactions({int limit = 100, int offset = 0}) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _transactions = await _apiService.getTransactions(limit: limit, offset: offset);
      await _localDb.cacheTransactions(_transactions);
      notifyListeners();
    } catch (e) {
      _transactions = await _localDb.getCachedTransactions();
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchTransactionsByDateRange({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _transactions = await _apiService.getTransactionsByDateRange(
        startDate: startDate,
        endDate: endDate,
      );
      notifyListeners();
    } catch (e) {
      _transactions = await _localDb.getCachedTransactions();
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Map<String, double> getSpendingByCategory() {
    Map<String, double> spending = {};
    for (final transaction in _transactions) {
      if (transaction.type == 'expense' && transaction.isConfirmed) {
        final category = transaction.categoryName ?? 'Uncategorized';
        spending.update(category, (value) => value + transaction.amount,
            ifAbsent: () => transaction.amount);
      }
    }
    return spending;
  }

  List<Transaction> getRecentTransactions({int limit = 10}) {
    return _transactions.take(limit).toList();
  }
}
