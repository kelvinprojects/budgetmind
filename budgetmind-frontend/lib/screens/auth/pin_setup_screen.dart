import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../services/biometric_service.dart';
import '../../theme/theme.dart';
import '../../widgets/pin_keypad.dart';

/// First-run PIN creation: enter six digits, then confirm them.
///
/// Shown after registration, and again after a "Forgot PIN" reset. On success
/// the user is offered biometric unlock if the device supports it.
class PinSetupScreen extends StatefulWidget {
  /// Where to go once the PIN is stored. Defaults to the main app.
  final String nextRoute;

  const PinSetupScreen({super.key, this.nextRoute = '/home'});

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  String _first = '';
  String _confirm = '';
  bool _isConfirming = false;
  bool _hasError = false;
  bool _isSaving = false;
  String? _message;

  String get _current => _isConfirming ? _confirm : _first;

  void _onChanged(String value) {
    setState(() {
      _hasError = false;
      _message = null;
      if (_isConfirming) {
        _confirm = value;
      } else {
        _first = value;
      }
    });
  }

  Future<void> _onCompleted() async {
    if (!_isConfirming) {
      // Move to the confirmation pass.
      setState(() {
        _isConfirming = true;
        _message = null;
      });
      return;
    }

    if (_confirm != _first) {
      setState(() {
        _hasError = true;
        _message = 'Those PINs did not match. Start again.';
      });
      await Future.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      setState(() {
        _first = '';
        _confirm = '';
        _isConfirming = false;
        _hasError = false;
      });
      return;
    }

    await _save();
  }

  Future<void> _save() async {
    setState(() {
      _isSaving = true;
      _message = null;
    });

    try {
      await ApiService().setupPin(_first);
      await ApiService().markUnlocked();
      if (!mounted) return;

      await _offerBiometrics();
      if (!mounted) return;

      Navigator.of(context).pushNamedAndRemoveUntil(widget.nextRoute, (route) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _hasError = true;
        _first = '';
        _confirm = '';
        _isConfirming = false;
        _message = 'Could not save your PIN. Check your connection and try again.';
      });
    }
  }

  /// Offers fingerprint unlock once the PIN exists, but only when the device
  /// actually has one enrolled - otherwise the prompt is just noise.
  Future<void> _offerBiometrics() async {
    final biometrics = BiometricService();
    await biometrics.refresh();
    if (!biometrics.shouldOfferSetup || !mounted) return;

    final label = await biometrics.friendlyName();
    if (!mounted) return;

    final wants = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: BudgetMindColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Enable $label?'),
        content: Text(
          'Unlock BudgetMind with $label instead of typing your PIN every time. '
          'You can change this later in Profile.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not now',
                style: TextStyle(color: BudgetMindColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: BudgetMindColors.primary,
              foregroundColor: Colors.white,
            ),
            child: Text('Enable $label'),
          ),
        ],
      ),
    );

    if (wants == true) {
      await biometrics.setEnabled(true);
    } else {
      await biometrics.dismissPrompt();
    }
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
                child: const Icon(Icons.lock_outline,
                    size: 30, color: BudgetMindColors.primary),
              ),
              const SizedBox(height: 20),
              Text(
                _isConfirming ? 'Confirm your PIN' : 'Create your PIN',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold, color: Colors.white),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _isConfirming
                    ? 'Enter the same six digits once more.'
                    : 'Pick six digits. You will use this to unlock the app.',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: BudgetMindColors.textMuted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              if (_message != null) ...[
                Text(
                  _message!,
                  style: const TextStyle(color: BudgetMindColors.danger, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
              ],
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: PinKeypad(
                      value: _current,
                      hasError: _hasError,
                      isBusy: _isSaving,
                      onChanged: _onChanged,
                      onCompleted: _onCompleted,
                    ),
                  ),
                ),
              ),
              if (_isSaving)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
