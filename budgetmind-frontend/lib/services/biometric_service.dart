import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth/error_codes.dart' as auth_error;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/constants.dart';

/// Wraps `local_auth` with the preference bookkeeping the app needs.
///
/// Three distinct states matter and are deliberately kept separate:
///   * [isAvailable]  - the device physically supports biometrics
///   * [isEnrolled]   - the user has registered a fingerprint/face with the OS
///   * [isEnabled]    - the user opted in to using it inside BudgetMind
///
/// Only the third is ours to store; the first two are asked of the platform
/// every time, since a user can add or remove a fingerprint at any point.
class BiometricService extends ChangeNotifier {
  static final BiometricService _instance = BiometricService._internal();
  factory BiometricService() => _instance;
  BiometricService._internal();

  final LocalAuthentication _auth = LocalAuthentication();

  bool _available = false;
  bool _enrolled = false;
  bool _enabled = false;
  bool _promptDismissed = false;
  String? _lastError;

  bool get isAvailable => _available;
  bool get isEnrolled => _enrolled;
  bool get isEnabled => _enabled;
  bool get promptDismissed => _promptDismissed;
  String? get lastError => _lastError;

  /// Usable right now: hardware present, a finger/face registered, opted in.
  bool get canAuthenticate => _available && _enrolled && _enabled;

  /// Worth asking the user to turn it on.
  bool get shouldOfferSetup => _available && _enrolled && !_enabled;

  Future<void> refresh() async {
    if (kIsWeb) {
      _available = false;
      _enrolled = false;
      notifyListeners();
      return;
    }

    try {
      _available = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      final enrolledTypes = await _auth.getAvailableBiometrics();
      _enrolled = canCheck && enrolledTypes.isNotEmpty;
    } on PlatformException catch (e) {
      _available = false;
      _enrolled = false;
      _lastError = e.message;
    } catch (_) {
      _available = false;
      _enrolled = false;
    }

    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(ApiConfig.biometricEnabledKey) ?? false;
    _promptDismissed = prefs.getBool(ApiConfig.biometricPromptDismissedKey) ?? false;

    notifyListeners();
  }

  /// Convenience alias used at app start-up.
  Future<bool> isBiometricAvailable() async {
    await refresh();
    return _available && _enrolled;
  }

  /// Records the user's choice. Enabling runs a confirmation prompt first so
  /// we never store an opt-in the hardware then refuses to honour.
  Future<bool> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();

    if (value) {
      final ok = await authenticate(
        reason: 'Confirm your fingerprint to enable quick unlock',
      );
      if (!ok) return false;
    }

    _enabled = value;
    await prefs.setBool(ApiConfig.biometricEnabledKey, value);
    notifyListeners();
    return true;
  }

  /// Remembers that the user said "not now", so the offer is not repeated
  /// every single session. They can still turn it on from Profile.
  Future<void> dismissPrompt() async {
    final prefs = await SharedPreferences.getInstance();
    _promptDismissed = true;
    await prefs.setBool(ApiConfig.biometricPromptDismissedKey, true);
    notifyListeners();
  }

  Future<void> resetPromptDismissal() async {
    final prefs = await SharedPreferences.getInstance();
    _promptDismissed = false;
    await prefs.remove(ApiConfig.biometricPromptDismissedKey);
    notifyListeners();
  }

  /// Runs the OS biometric prompt. Returns false (never throws) on any
  /// failure so callers can simply fall back to the PIN.
  Future<bool> authenticate({
    String reason = 'Unlock BudgetMind',
  }) async {
    if (kIsWeb) return false;

    try {
      _lastError = null;
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
          useErrorDialogs: true,
        ),
      );
    } on PlatformException catch (e) {
      switch (e.code) {
        case auth_error.notAvailable:
          _lastError = 'Biometric hardware is not available on this device.';
          break;
        case auth_error.notEnrolled:
          _lastError = 'No fingerprint or face is registered on this device.';
          break;
        case auth_error.lockedOut:
        case auth_error.permanentlyLockedOut:
          _lastError = 'Too many attempts. Use your PIN instead.';
          break;
        case auth_error.passcodeNotSet:
          _lastError = 'Set a device screen lock to use biometrics.';
          break;
        default:
          _lastError = e.message ?? 'Biometric authentication failed.';
      }
      notifyListeners();
      return false;
    } catch (e) {
      _lastError = 'Biometric authentication failed.';
      notifyListeners();
      return false;
    }
  }

  /// Human-readable name for whatever the device offers, for button labels.
  Future<String> friendlyName() async {
    if (kIsWeb) return 'Biometrics';
    try {
      final types = await _auth.getAvailableBiometrics();
      if (types.contains(BiometricType.face)) return 'Face Unlock';
      if (types.contains(BiometricType.fingerprint)) return 'Fingerprint';
      if (types.contains(BiometricType.iris)) return 'Iris';
      return 'Biometrics';
    } catch (_) {
      return 'Biometrics';
    }
  }
}
