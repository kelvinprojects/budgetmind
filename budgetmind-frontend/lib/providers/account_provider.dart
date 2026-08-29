import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class AccountProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  List<Account> _accounts = [];
  Account? _selectedAccount;
  double _totalBalance = 0;
  bool _isLoading = false;
  String? _error;

  // Getters
  List<Account> get accounts => _accounts;
  List<Account> get favoriteAccounts => _accounts.where((a) => a.isFavorite).toList();
  Account? get selectedAccount => _selectedAccount;
  bool get isLoading => _isLoading;
  String? get error => _error;
  double get totalBalance => _totalBalance > 0
      ? _totalBalance
      : _accounts.fold(0.0, (sum, acc) => sum + acc.currentBalance);

  Future<void> createAccount({
    required String name,
    required String type,
    required double startingBalance,
    bool isFavorite = false,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final account = await _apiService.createAccount(
        name: name,
        type: type,
        startingBalance: startingBalance,
        isFavorite: isFavorite,
      );

      _accounts.add(account);
      _recalculateTotalBalance();
      notifyListeners();
    } catch (e) {
      _error = 'Failed to create account: $e';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchAccounts() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _accounts = await _apiService.getAccounts();
      _recalculateTotalBalance();
      notifyListeners();
    } catch (e) {
      _error = 'Failed to fetch accounts: $e';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchSummary() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final summary = await _apiService.getAccountSummary();
      _totalBalance = summary['totalBalance'];
      _accounts = summary['sources'];
      notifyListeners();
    } catch (e) {
      // Fallback to fetchAccounts if summary is unavailable
      await fetchAccounts();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> toggleFavorite(String accountId) async {
    final index = _accounts.indexWhere((a) => a.id == accountId);
    if (index < 0) return;

    final targetAccount = _accounts[index];
    final newFavoriteStatus = !targetAccount.isFavorite;

    // Optimistic update
    _accounts[index] = targetAccount.copyWith(isFavorite: newFavoriteStatus);
    notifyListeners();

    try {
      final updated = await _apiService.toggleAccountFavorite(accountId, newFavoriteStatus);
      _accounts[index] = updated;
      notifyListeners();
    } catch (e) {
      // Revert on failure
      _accounts[index] = targetAccount;
      _error = 'Failed to toggle favorite: $e';
      notifyListeners();
    }
  }

  void selectAccount(Account account) {
    _selectedAccount = account;
    notifyListeners();
  }

  Future<void> adjustBalance({
    required String accountId,
    required double newBalance,
    String reason = 'manual_adjustment',
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _apiService.adjustAccountBalance(
        accountId: accountId,
        newBalance: newBalance,
        reason: reason,
      );

      // Update local state
      final index = _accounts.indexWhere((a) => a.id == accountId);
      if (index >= 0) {
        final oldAccount = _accounts[index];
        _accounts[index] = oldAccount.copyWith(currentBalance: newBalance);
        if (_selectedAccount?.id == accountId) {
          _selectedAccount = _accounts[index];
        }
      }
      _recalculateTotalBalance();
      notifyListeners();
    } catch (e) {
      _error = 'Failed to adjust balance: $e';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _recalculateTotalBalance() {
    _totalBalance = _accounts.fold(0.0, (sum, acc) => sum + acc.currentBalance);
  }
}
