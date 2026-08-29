import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class BudgetProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  BudgetCycle? _currentCycle;
  final List<BudgetCycle> _cycles = [];
  Map<String, dynamic>? _cycleAnalytics;
  bool _isLoading = false;
  String? _error;

  // Getters
  BudgetCycle? get currentCycle => _currentCycle;
  List<BudgetCycle> get cycles => _cycles;
  Map<String, dynamic>? get cycleAnalytics => _cycleAnalytics;
  bool get isLoading => _isLoading;
  String? get error => _error;

  bool get hasBudgetCycle => _currentCycle != null;

  Future<void> setupBudgetCycle({
    required DateTime startDate,
    required DateTime endDate,
    required double budgetAmount,
    required String paydayRule,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _currentCycle = await _apiService.setupBudgetCycle(
        startDate: startDate,
        endDate: endDate,
        budgetAmount: budgetAmount,
        paydayRule: paydayRule,
      );

      notifyListeners();
    } catch (e) {
      _error = 'Failed to setup budget cycle: $e';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchCurrentCycle() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final cycleData = await _apiService.getCurrentCycle();
      _currentCycle = BudgetCycle.fromMap(cycleData);
      notifyListeners();
    } catch (e) {
      _error = 'No active budget cycle found';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchCycles() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      // Implement when available
      notifyListeners();
    } catch (e) {
      _error = 'Failed to fetch cycles: $e';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchCycleAnalytics(String cycleId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _cycleAnalytics = await _apiService.getCycleAnalytics(cycleId);
      notifyListeners();
    } catch (e) {
      _error = 'Failed to fetch analytics: $e';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
