import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter/foundation.dart';

class AuthService extends ChangeNotifier {
  final firebase_auth.FirebaseAuth _firebaseAuth = firebase_auth.FirebaseAuth.instance;
  
  firebase_auth.User? _currentUser;
  String? _idToken;
  bool _isLoading = false;
  String? _error;

  // Getters
  firebase_auth.User? get currentUser => _currentUser;
  String? get idToken => _idToken;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _isLoading;
  String? get error => _error;

  AuthService() {
    _firebaseAuth.authStateChanges().listen(_onAuthStateChanged);
  }

  void _onAuthStateChanged(firebase_auth.User? user) {
    _currentUser = user;
    notifyListeners();
  }

  Future<String?> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final userCredential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      _currentUser = userCredential.user;
      _idToken = await _currentUser?.getIdToken();
      notifyListeners();
      return _idToken;
    } on firebase_auth.FirebaseAuthException catch (e) {
      _error = e.message ?? 'Sign up failed';
      notifyListeners();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final userCredential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      _currentUser = userCredential.user;
      _idToken = await _currentUser?.getIdToken();
      notifyListeners();
      return _idToken;
    } on firebase_auth.FirebaseAuthException catch (e) {
      _error = e.message ?? 'Sign in failed';
      notifyListeners();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> signInWithPhoneNumber({required String phoneNumber}) async {
    try {
      _isLoading = true;
      _error = 'Phone sign-in is not supported in this build';
      notifyListeners();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    try {
      _isLoading = true;
      notifyListeners();
      await _firebaseAuth.signOut();
      _currentUser = null;
      _idToken = null;
      notifyListeners();
    } catch (e) {
      _error = 'Sign out failed';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> getIdToken({bool forceRefresh = false}) async {
    try {
      if (_currentUser != null) {
        _idToken = await _currentUser!.getIdToken(forceRefresh);
        return _idToken;
      }
      return null;
    } catch (e) {
      _error = 'Failed to get ID token';
      notifyListeners();
      return null;
    }
  }
}

// Custom Recaptcha Verifier for web - minimal implementation
class RecaptchaVerifier {
  final Function(String)? onSuccess;
  final Function(FirebaseException)? onError;
  final Function(FirebaseException)? onTimeout;

  RecaptchaVerifier({
    this.onSuccess,
    this.onError,
    this.onTimeout,
  });
}

class FirebaseException implements Exception {
  final String message;
  FirebaseException(this.message);

  @override
  String toString() => message;
}
