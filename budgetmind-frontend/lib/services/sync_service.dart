import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'api_service.dart';
import 'local_database_service.dart';

class SyncService extends ChangeNotifier {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final ApiService _apiService = ApiService();
  final LocalDatabaseService _localDb = LocalDatabaseService();

  bool _isSyncing = false;
  int _pendingCount = 0;
  String? _lastSyncError;

  bool get isSyncing => _isSyncing;
  int get pendingCount => _pendingCount;
  String? get lastSyncError => _lastSyncError;

  Future<void> init() async {
    await updatePendingCount();
  }

  Future<void> updatePendingCount() async {
    if (kIsWeb) return;
    final pending = await _localDb.getPendingMutations();
    _pendingCount = pending.length;
    notifyListeners();
  }

  Future<void> syncAll() async {
    if (_isSyncing || kIsWeb) return;

    try {
      _isSyncing = true;
      _lastSyncError = null;
      notifyListeners();

      final hasToken = await _apiService.hasToken();
      if (!hasToken) {
        _isSyncing = false;
        notifyListeners();
        return;
      }

      final pendingMutations = await _localDb.getPendingMutations();

      for (var mutation in pendingMutations) {
        final id = mutation['id'] as String;
        final endpoint = mutation['endpoint'] as String;
        final method = (mutation['method'] as String).toUpperCase();
        final payload = jsonDecode(mutation['payload'] as String) as Map<String, dynamic>;

        try {
          if (method == 'POST' && endpoint.contains('transactions')) {
            await _apiService.createTransaction(
              type: payload['type'],
              amount: (payload['amount'] as num).toDouble(),
              fromAccountId: payload['fromAccountId'],
              toAccountId: payload['toAccountId'],
              categoryId: payload['categoryId'],
              merchant: payload['merchant'],
              description: payload['description'],
              transactionDate: payload['transactionDate'] != null
                  ? DateTime.parse(payload['transactionDate'])
                  : DateTime.now(),
              confirmOverdraft: payload['confirmOverdraft'] == true,
            );
          } else if (method == 'POST' && endpoint.contains('accounts')) {
            await _apiService.createAccount(
              name: payload['name'],
              type: payload['type'],
              startingBalance: (payload['startingBalance'] as num).toDouble(),
              isFavorite: payload['isFavorite'] == true,
            );
          } else if (method == 'PATCH' && endpoint.contains('balance')) {
            await _apiService.adjustAccountBalance(
              accountId: payload['accountId'],
              newBalance: (payload['newBalance'] as num).toDouble(),
              reason: payload['reason'] ?? 'offline_sync',
            );
          } else if (method == 'POST' && endpoint.contains('categories')) {
            await _apiService.createCategory(payload['name']);
          }

          // Remove mutation upon successful execution
          await _localDb.removeMutation(id);
        } catch (e) {
          debugPrint('Sync mutation $id failed: $e');
        }
      }

      // Refresh cached collections from server
      try {
        await _apiService.getAccounts();
        await _apiService.getTransactions();
        await _apiService.getCategories();
      } catch (_) {}

      await updatePendingCount();
    } catch (e) {
      _lastSyncError = 'Sync error: $e';
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }
}
