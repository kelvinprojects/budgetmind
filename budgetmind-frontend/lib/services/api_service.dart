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
    await _preferences.remove(ApiConfig.hasPinKey);
    await _preferences.remove(ApiConfig.lastUnlockKey);
  }

  Future<bool> hasToken() async {
    return _preferences.containsKey(ApiConfig.tokenKey);
  }

  /// Locally cached "this account has a PIN" flag.
  ///
  /// The server is authoritative, but on a cold start it may be unreachable and
  /// the splash screen still has to decide which gate to show. Returns null
  /// when we have never recorded it, so the caller can distinguish "no PIN"
  /// from "don't know".
  Future<void> setHasPinCached(bool value) async {
    await _preferences.setBool(ApiConfig.hasPinKey, value);
  }

  Future<bool?> getHasPinCached() async {
    if (!_preferences.containsKey(ApiConfig.hasPinKey)) return null;
    return _preferences.getBool(ApiConfig.hasPinKey);
  }

  /// Records the moment the app was last unlocked, so a brief trip to another
  /// app does not force a fresh PIN entry.
  Future<void> markUnlocked() async {
    await _preferences.setInt(
      ApiConfig.lastUnlockKey,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<bool> unlockIsStale({Duration maxAge = const Duration(minutes: 3)}) async {
    final last = _preferences.getInt(ApiConfig.lastUnlockKey);
    if (last == null) return true;
    final age = DateTime.now().millisecondsSinceEpoch - last;
    return age > maxAge.inMilliseconds;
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

  /// Saves any subset of the editable profile fields. Only non-null values are
  /// sent, so a partial edit never blanks the untouched columns.
  Future<User> updateProfile({
    String? fullName,
    String? username,
    String? phoneNumber,
    String? email,
    String? preferredCurrency,
    bool? biometricEnabled,
  }) async {
    final payload = <String, dynamic>{};
    if (fullName != null) payload['fullName'] = fullName;
    if (username != null) payload['username'] = username;
    if (phoneNumber != null) payload['phoneNumber'] = phoneNumber;
    if (email != null) payload['email'] = email;
    if (preferredCurrency != null) payload['preferredCurrency'] = preferredCurrency;
    if (biometricEnabled != null) payload['biometricEnabled'] = biometricEnabled;

    if (payload.isEmpty) {
      throw Exception('Nothing to update');
    }

    final response = await _dio.patch(ApiConfig.authProfile, data: payload);
    final user = User.fromMap(response.data['user']);
    await saveCachedUser(user);
    return user;
  }

  // ------------------------------------------------------------- App PIN ---

  /// Whether this account already has a PIN, and if biometrics are opted in.
  Future<Map<String, bool>> getPinStatus() async {
    final response = await _dio.get(ApiConfig.pinStatus);
    return {
      'hasPin': response.data['hasPin'] == true,
      'biometricEnabled': response.data['biometricEnabled'] == true,
    };
  }

  Future<bool> setupPin(String pin) async {
    final response = await _dio.post(ApiConfig.pinSetup, data: {'pin': pin});
    await _preferences.setBool(ApiConfig.hasPinKey, true);
    return response.data['success'] == true;
  }

  /// Returns false on a wrong PIN rather than throwing, so the screen can just
  /// shake and let the user retry.
  Future<bool> verifyPin(String pin) async {
    try {
      final response = await _dio.post(ApiConfig.pinVerify, data: {'pin': pin});
      return response.data['success'] == true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) return false;
      rethrow;
    }
  }

  /// Clears the stored PIN after an OTP check so a new one can be set.
  Future<bool> resetPinWithOtp(String code) async {
    try {
      final response = await _dio.post(ApiConfig.pinReset, data: {'code': code});
      if (response.data['success'] == true) {
        await _preferences.setBool(ApiConfig.hasPinKey, false);
        return true;
      }
      return false;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) return false;
      rethrow;
    }
  }

  // ----------------------------------------------------------------- OTP ---

  /// Requests a fresh code. Outside production the backend echoes the code back
  /// as `devCode` so the flow is testable without an SMS provider wired up.
  Future<Map<String, dynamic>> sendOtp() async {
    final response = await _dio.post(ApiConfig.otpSend);
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<bool> verifyOtp(String code) async {
    try {
      final response = await _dio.post(ApiConfig.otpVerify, data: {'code': code});
      return response.data['success'] == true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) return false;
      rethrow;
    }
  }

  // --------------------------------------------------------------- Admin ---

  Future<void> saveAdminToken(String token) async {
    await _preferences.setString(ApiConfig.adminTokenKey, token);
  }

  Future<String?> getAdminToken() async {
    return _preferences.getString(ApiConfig.adminTokenKey);
  }

  Future<void> clearAdminToken() async {
    await _preferences.remove(ApiConfig.adminTokenKey);
  }

  /// Admin requests carry their own scoped token, not the user token that the
  /// default interceptor attaches.
  Options _adminOptions(String token) =>
      Options(headers: {'Authorization': 'Bearer $token'});

  Future<Map<String, dynamic>> adminLogin({
    required String email,
    required String password,
    required String otp,
  }) async {
    final response = await _dio.post(
      ApiConfig.adminLogin,
      data: {'email': email, 'password': password, 'otp': otp},
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    if (data['token'] != null) {
      await saveAdminToken(data['token'] as String);
    }
    return data;
  }

  Future<Map<String, dynamic>> _adminGet(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final token = await getAdminToken();
    if (token == null) {
      throw Exception('Admin session expired. Please sign in again.');
    }
    final response = await _dio.get(
      path,
      queryParameters: query,
      options: _adminOptions(token),
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> getAdminProfile() async {
    final data = await _adminGet(ApiConfig.adminMe);
    return Map<String, dynamic>.from(data['admin'] as Map);
  }

  Future<Map<String, dynamic>> getAdminStats() async {
    final data = await _adminGet(ApiConfig.adminStats);
    return Map<String, dynamic>.from(data['stats'] as Map);
  }

  Future<List<Map<String, dynamic>>> getAdminUsers({
    int limit = 50,
    int offset = 0,
    String? search,
  }) async {
    final data = await _adminGet(ApiConfig.adminUsers, query: {
      'limit': limit,
      'offset': offset,
      if (search != null && search.isNotEmpty) 'search': search,
    });
    return ((data['users'] ?? []) as List)
        .map((u) => Map<String, dynamic>.from(u as Map))
        .toList();
  }

  Future<Map<String, dynamic>> getAdminUserDetail(String userId) async {
    return _adminGet('${ApiConfig.adminUsers}/$userId');
  }

  Future<List<Map<String, dynamic>>> getAdminTransactions({
    int limit = 100,
    int offset = 0,
    String? type,
    String? status,
    String? userId,
  }) async {
    final data = await _adminGet(ApiConfig.adminTransactions, query: {
      'limit': limit,
      'offset': offset,
      if (type != null && type.isNotEmpty) 'type': type,
      if (status != null && status.isNotEmpty) 'status': status,
      if (userId != null && userId.isNotEmpty) 'userId': userId,
    });
    return ((data['transactions'] ?? []) as List)
        .map((t) => Map<String, dynamic>.from(t as Map))
        .toList();
  }

  Future<Map<String, dynamic>> getAdminReports() async {
    final data = await _adminGet(ApiConfig.adminReports);
    return Map<String, dynamic>.from(data['reports'] as Map);
  }

  Future<Map<String, dynamic>> updateAdminCredentials({
    String? email,
    String? password,
    String? otp,
  }) async {
    final token = await getAdminToken();
    if (token == null) {
      throw Exception('Admin session expired. Please sign in again.');
    }

    final payload = <String, dynamic>{};
    if (email != null && email.isNotEmpty) payload['email'] = email;
    if (password != null && password.isNotEmpty) payload['password'] = password;
    if (otp != null && otp.isNotEmpty) payload['otp'] = otp;

    final response = await _dio.patch(
      ApiConfig.adminCredentials,
      data: payload,
      options: _adminOptions(token),
    );
    return Map<String, dynamic>.from(response.data as Map);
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
