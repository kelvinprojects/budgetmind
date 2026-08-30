import 'package:flutter/foundation.dart' show ChangeNotifier;
import '../models/models.dart';
import '../services/api_service.dart';

class CategoryProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  List<Category> _categories = [];
  bool _isLoading = false;
  String? _error;

  // Getters
  List<Category> get categories => _categories;
  List<Category> get defaultCategories => _categories.where((c) => !c.custom).toList();
  List<Category> get customCategories => _categories.where((c) => c.custom).toList();
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> fetchCategories() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _categories = await _apiService.getCategories();
      notifyListeners();
    } catch (e) {
      _error = 'Failed to fetch categories: $e';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> createCategory(String name) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final category = await _apiService.createCategory(name);
      _categories.add(category);
      notifyListeners();
    } catch (e) {
      _error = 'Failed to create category: $e';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateCategory(String categoryId, String newName) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final updated = await _apiService.updateCategory(categoryId, newName);
      final index = _categories.indexWhere((c) => c.id == categoryId);
      if (index >= 0) {
        _categories[index] = updated;
      }
      notifyListeners();
    } catch (e) {
      _error = 'Failed to update category: $e';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteCategory(String categoryId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _apiService.deleteCategory(categoryId);
      _categories.removeWhere((c) => c.id == categoryId);
      notifyListeners();
    } catch (e) {
      _error = 'Failed to delete category: $e';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Category? getCategoryById(String id) {
    try {
      return _categories.firstWhere((c) => c.id == id);
    } catch (e) {
      return null;
    }
  }
}
