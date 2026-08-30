import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/constants.dart';
import '../models/models.dart';
import 'local_database_service.dart';

class ApiService {
  late final Dio _dio;
  late final SharedPreferences _preferences;

  static final ApiService _instance = ApiService._internal();

  factory ApiService() {
    return _instance;
  }

  ApiService._internal();

  Future<void> init() async {
    _preferences = await SharedPreferences.getInstance();
    
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.timeout,
        receiveTimeout: ApiConfig.timeout,
        contentType: 'application/json',
      ),
    );

    // Add authorization interceptor
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await getToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (error, handler) {
          if (error.response?.statusCode == 401) {
            // Token expired - clear and redirect to login
            clearToken();
          }
          return handler.next(error);
        },
      ),
    );
  }

  // Token Management
  Future<void> saveToken(String token) async {
    await _preferences.setString(ApiConfig.tokenKey, token);
  }

  Future<String?> getToken() async {
    return _preferences.getString(ApiConfig.tokenKey);
  }

  Future<void> clearToken() async {
    await _preferences.remove(ApiConfig.tokenKey);
    await _preferences.remove(ApiConfig.userKey);
  }

  Future<bool> hasToken() async {
    return _preferences.containsKey(ApiConfig.tokenKey);
  }

  // Cached User Profile
  Future<void> saveCachedUser(User user) async {
    await _preferences.setString(ApiConfig.userKey, user.toJson());
  }

  Future<User?> getCachedUser() async {
    final raw = _preferences.getString(ApiConfig.userKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        return User.fromJson(raw);
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  Future<Response> postWithToken(
    String path, {
    dynamic data,
    required String bearerToken,
  }) async {
    return await _dio.post(
      path,
      data: data,
      options: Options(
        headers: {
          'Authorization': 'Bearer $bearerToken',
        },
      ),
    );
  }

  // Auth Endpoints
  Future<Map<String, dynamic>> register({
    required String idToken,
    required String email,
    required String phoneNumber,
    required String fullName,
    String preferredCurrency = 'KES',
  }) async {
    final response = await postWithToken(
      ApiConfig.authRegister,
      data: {
        'email': email,
        'phoneNumber': phoneNumber,
        'fullName': fullName,
        'preferredCurrency': preferredCurrency,
      },
      bearerToken: idToken,
    );
    if (response.data['user'] != null) {
      await saveCachedUser(User.fromMap(response.data['user']));
    }
    return response.data;
  }

  Future<Map<String, dynamic>> login(String idToken) async {
    final response = await postWithToken(
      ApiConfig.authLogin,
      data: {},
      bearerToken: idToken,
    );
    if (response.data['user'] != null) {
      await saveCachedUser(User.fromMap(response.data['user']));
    }
    return response.data;
  }

  Future<User> getCurrentUser() async {
    final response = await _dio.get(ApiConfig.authMe);
    final user = User.fromMap(response.data['user']);
    await saveCachedUser(user);
    return user;
  }

  // Account Endpoints
  Future<Account> createAccount({
    required String name,
    required String type,
    required double startingBalance,
    bool isFavorite = false,
  }) async {
    final response = await _dio.post(
      ApiConfig.accounts,
      data: {
        'name': name,
        'type': type,
        'startingBalance': startingBalance,
        'isFavorite': isFavorite,
      },
    );
    return Account.fromMap(response.data['account']);
  }

  Future<List<Account>> getAccounts() async {
    try {
      final response = await _dio.get(ApiConfig.accounts);
      final accounts = (response.data['accounts'] as List)
          .map((a) => Account.fromMap(a))
          .toList();
      // Cache accounts for offline use
      await LocalDatabaseService().cacheAccounts(accounts);
      return accounts;
    } catch (e) {
      // Fallback to local cache
      return await LocalDatabaseService().getCachedAccounts();
    }
  }

  Future<Map<String, dynamic>> getAccountSummary() async {
    final response = await _dio.get('${ApiConfig.accounts}/summary');
    return {
      'totalBalance': (response.data['totalBalance'] ?? 0).toDouble(),
      'sources': ((response.data['sources'] ?? []) as List)
          .map((s) => Account.fromMap(s))
          .toList(),
    };
  }

  Future<Account> toggleAccountFavorite(String accountId, bool isFavorite) async {
    final response = await _dio.patch(
      '${ApiConfig.accounts}/$accountId/favorite',
      data: {
        'isFavorite': isFavorite,
      },
    );
    return Account.fromMap(response.data['account']);
  }

  Future<void> adjustAccountBalance({
    required String accountId,
    required double newBalance,
    String reason = 'manual_adjustment',
  }) async {
    await _dio.patch(
      '${ApiConfig.accounts}/$accountId/balance',
      data: {
        'newBalance': newBalance,
        'reason': reason,
      },
    );
  }

  // Transaction Endpoints
  Future<Transaction> createTransaction({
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
    final response = await _dio.post(
      ApiConfig.transactions,
      data: {
        'type': type,
        'amount': amount,
        'fromAccountId': fromAccountId,
        'toAccountId': toAccountId,
        'categoryId': categoryId,
        'mindsetTagId': mindsetTagId,
        'merchant': merchant,
        'description': description,
        'transactionDate': (transactionDate ?? DateTime.now()).toIso8601String(),
        'confirmOverdraft': confirmOverdraft,
      },
    );
    return Transaction.fromMap(response.data['transaction']);
  }

  Future<List<Transaction>> getTransactions({int limit = 100, int offset = 0}) async {
    try {
      final response = await _dio.get(
        ApiConfig.transactions,
        queryParameters: {'limit': limit, 'offset': offset},
      );
      final transactions = (response.data['transactions'] as List)
          .map((t) => Transaction.fromMap(t))
          .toList();
      // Cache transactions for offline use
      if (offset == 0) {
        await LocalDatabaseService().cacheTransactions(transactions);
      }
      return transactions;
    } catch (e) {
      // Fallback to local cache
      return await LocalDatabaseService().getCachedTransactions();
    }
  }

  Future<List<Transaction>> getTransactionsByDateRange({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final response = await _dio.get(
      '${ApiConfig.transactions}/range',
      queryParameters: {
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
      },
    );
    final transactions = (response.data['transactions'] as List)
        .map((t) => Transaction.fromMap(t))
        .toList();
    return transactions;
  }

  // Budget Endpoints
  Future<BudgetCycle> setupBudgetCycle({
    required DateTime startDate,
    required DateTime endDate,
    required double budgetAmount,
    required String paydayRule,
  }) async {
    final response = await _dio.post(
      ApiConfig.budget,
      data: {
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'budgetAmount': budgetAmount,
        'paydayRule': paydayRule,
      },
    );
    return BudgetCycle.fromMap(response.data['cycle']);
  }

  Future<Map<String, dynamic>> getCurrentCycle() async {
    final response = await _dio.get('${ApiConfig.budget}/current');
    return response.data['cycle'];
  }

  Future<Map<String, dynamic>> getCycleAnalytics(String cycleId) async {
    final response = await _dio.get('${ApiConfig.budget}/$cycleId/analytics');
    return response.data['analytics'];
  }

  // Category Endpoints
  Future<List<Category>> getCategories() async {
    final response = await _dio.get(ApiConfig.categories);
    final categories = (response.data['categories'] as List?)
        ?.map((c) => Category.fromMap(c))
        .toList() ??
        [];
    return categories;
  }

  Future<Category> createCategory(String name) async {
    final response = await _dio.post(
      ApiConfig.categories,
      data: {'name': name},
    );
    return Category.fromMap(response.data['category']);
  }

  Future<Category> updateCategory(String categoryId, String name) async {
    final response = await _dio.patch(
      '${ApiConfig.categories}/$categoryId',
      data: {'name': name},
    );
    return Category.fromMap(response.data['category']);
  }

  Future<void> deleteCategory(String categoryId) async {
    await _dio.delete('${ApiConfig.categories}/$categoryId');
  }
}
