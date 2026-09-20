import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../services/biometric_service.dart';
import '../../theme/theme.dart';
import '../../widgets/pin_keypad.dart';
import 'otp_screen.dart';

/// Unlock gate shown on every cold start (and after the app returns from the
/// background) once a PIN exists.
class PinVerifyScreen extends StatefulWidget {
  final String nextRoute;

  const PinVerifyScreen({super.key, this.nextRoute = '/home'});

  @override
  State<PinVerifyScreen> createState() => _PinVerifyScreenState();
}

class _PinVerifyScreenState extends State<PinVerifyScreen> {
  final BiometricService _biometrics = BiometricService();

  String _pin = '';
  bool _hasError = false;
  bool _isChecking = false;
  int _attempts = 0;
  String? _message;
  String _biometricLabel = 'Fingerprint';

  /// After this many wrong tries we stop shaking silently and point the user
  /// at the reset path rather than letting them grind away.
  static const int _attemptsBeforeHint = 3;

  @override
  void initState() {
    super.initState();
    _initBiometrics();
  }

  Future<void> _initBiometrics() async {
    await _biometrics.refresh();
    if (!mounted) return;

    final label = await _biometrics.friendlyName();
    if (!mounted) return;
    setState(() => _biometricLabel = label);

    // Offer the biometric prompt immediately so the common case is one tap.
    if (_biometrics.canAuthenticate) {
      _tryBiometric();
    }
  }

  Future<void> _tryBiometric() async {
    final ok = await _biometrics.authenticate(reason: 'Unlock BudgetMind');
    if (!mounted) return;

    if (ok) {
      _unlock();
    } else if (_biometrics.lastError != null) {
      setState(() => _message = _biometrics.lastError);
    }
  }

  void _onChanged(String value) {
    setState(() {
      _pin = value;
      _hasError = false;
      if (_attempts < _attemptsBeforeHint) _message = null;
    });
  }

  Future<void> _onCompleted() async {
    setState(() {
      _isChecking = true;
      _message = null;
    });

    bool ok;
    try {
      ok = await ApiService().verifyPin(_pin);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isChecking = false;
        _hasError = true;
        _pin = '';
        _message = 'Could not reach the server. Check your connection.';
      });
      return;
    }

    if (!mounted) return;

    if (ok) {
      _unlock();
      return;
    }

    _attempts += 1;
    setState(() {
      _isChecking = false;
      _hasError = true;
      _pin = '';
      _message = _attempts >= _attemptsBeforeHint
          ? 'Still not right. Use "Forgot PIN" to reset it by email code.'
          : 'Incorrect PIN. Try again.';
    });
  }

  void _unlock() {
    // Stamp the unlock so a short trip to another app does not force a
    // re-entry the moment the user comes back.
    ApiService().markUnlocked();
    Navigator.of(context).pushNamedAndRemoveUntil(widget.nextRoute, (route) => false);
  }

  /// Sends an OTP, collects it, and on success clears the PIN so the user can
  /// set a fresh one.
  Future<void> _forgotPin() async {
    setState(() {
      _isChecking = true;
      _message = null;
    });

    try {
      final result = await ApiService().sendOtp();
      if (!mounted) return;
      setState(() => _isChecking = false);

      final code = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => OtpScreen(
            title: 'Reset your PIN',
            subtitle: 'Enter the 6-digit code we sent you to clear your current PIN.',
            devCode: result['devCode']?.toString(),
            // Returns the code rather than verifying, so the reset endpoint
            // consumes it in a single step.
            returnCodeOnly: true,
          ),
        ),
      );

      if (code == null || !mounted) return;

      setState(() => _isChecking = true);
      final cleared = await ApiService().resetPinWithOtp(code);
      if (!mounted) return;

      setState(() => _isChecking = false);

      if (cleared) {
        Navigator.of(context).pushNamedAndRemoveUntil('/pin-setup', (route) => false);
      } else {
        setState(() => _message = 'That code was not valid. Request a new one.');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isChecking = false;
        _message = 'Could not start the reset. Try again shortly.';
      });
    }
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BudgetMindColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Sign out?'),
        content: const Text(
          'You will need your email and password to sign back in.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel',
                style: TextStyle(color: BudgetMindColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: BudgetMindColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await ApiService().clearToken();
    if (!mounted) return;
    await context.read<AuthService>().signOut();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              const SizedBox(height: 24),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: BudgetMindColors.primary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(Icons.shield_outlined,
                    size: 30, color: BudgetMindColors.primary),
              ),
              const SizedBox(height: 20),
              Text(
                'Enter your PIN',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                'Six digits to unlock BudgetMind.',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: BudgetMindColors.textMuted),
              ),
              const SizedBox(height: 24),
              if (_message != null) ...[
                Text(
                  _message!,
                  style: const TextStyle(color: BudgetMindColors.danger, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
              ],
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: PinKeypad(
                      value: _pin,
                      hasError: _hasError,
                      isBusy: _isChecking,
                      onChanged: _onChanged,
                      onCompleted: _onCompleted,
                      leadingAction: _biometrics.canAuthenticate
                          ? IconButton(
                              onPressed: _isChecking ? null : _tryBiometric,
                              icon: const Icon(Icons.fingerprint),
                              iconSize: 30,
                              color: BudgetMindColors.accent,
                              tooltip: 'Use $_biometricLabel',
                            )
                          : null,
                    ),
                  ),
                ),
              ),
              if (_isChecking)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _isChecking ? null : _forgotPin,
                    child: const Text('Forgot PIN?',
                        style: TextStyle(color: BudgetMindColors.accent)),
                  ),
                  TextButton(
                    onPressed: _isChecking ? null : _signOut,
                    child: const Text('Sign out',
                        style: TextStyle(color: BudgetMindColors.textMuted)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
