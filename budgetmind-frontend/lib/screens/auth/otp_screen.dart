import 'dart:async';

import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../theme/theme.dart';
import '../../widgets/pin_keypad.dart';

/// Six-digit verification code entry with a resend countdown.
///
/// Two modes:
///   * default          - verifies the code against the backend and pops `true`
///   * [returnCodeOnly] - pops the raw code so the caller can spend it on a
///                        single-use endpoint (e.g. PIN reset) without burning
///                        the OTP on a separate verify call first.
class OtpScreen extends StatefulWidget {
  final String title;
  final String subtitle;

  /// Populated outside production so the flow is usable before an SMS provider
  /// is wired up. Never set in a production build.
  final String? devCode;

  final bool returnCodeOnly;

  const OtpScreen({
    super.key,
    this.title = 'Verify it\'s you',
    this.subtitle = 'Enter the 6-digit code we just sent you.',
    this.devCode,
    this.returnCodeOnly = false,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  static const int _resendSeconds = 60;

  String _code = '';
  bool _hasError = false;
  bool _isBusy = false;
  String? _message;
  String? _devCode;

  Timer? _timer;
  int _secondsLeft = _resendSeconds;

  @override
  void initState() {
    super.initState();
    _devCode = widget.devCode;
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _secondsLeft = _resendSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _secondsLeft -= 1;
        if (_secondsLeft <= 0) t.cancel();
      });
    });
  }

  void _onChanged(String value) {
    setState(() {
      _code = value;
      _hasError = false;
      _message = null;
    });
  }

  Future<void> _onCompleted() async {
    if (widget.returnCodeOnly) {
      Navigator.of(context).pop(_code);
      return;
    }

    setState(() {
      _isBusy = true;
      _message = null;
    });

    try {
      final ok = await ApiService().verifyOtp(_code);
      if (!mounted) return;

      if (ok) {
        Navigator.of(context).pop(true);
        return;
      }

      setState(() {
        _isBusy = false;
        _hasError = true;
        _code = '';
        _message = 'That code is not valid or has expired.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _hasError = true;
        _code = '';
        _message = 'Could not verify the code. Check your connection.';
      });
    }
  }

  Future<void> _resend() async {
    if (_secondsLeft > 0) return;

    setState(() {
      _isBusy = true;
      _message = null;
    });

    try {
      final result = await ApiService().sendOtp();
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _devCode = result['devCode']?.toString();
        _message = 'A new code is on its way.';
        _code = '';
      });
      _startCountdown();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _message = 'Could not resend the code. Try again shortly.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _isBusy ? null : () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: BudgetMindColors.accent.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(Icons.mark_email_read_outlined,
                    size: 30, color: BudgetMindColors.accent),
              ),
              const SizedBox(height: 20),
              Text(
                widget.title,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold, color: Colors.white),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                widget.subtitle,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: BudgetMindColors.textMuted),
                textAlign: TextAlign.center,
              ),

              // Development affordance: the backend echoes the code back when
              // NODE_ENV is not production, so testing needs no SMS gateway.
              if (_devCode != null && _devCode!.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.withOpacity(0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.developer_mode, size: 16, color: Colors.amber),
                      const SizedBox(width: 8),
                      Text(
                        'Dev code: $_devCode',
                        style: const TextStyle(color: Colors.amber, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),
              if (_message != null) ...[
                Text(
                  _message!,
                  style: TextStyle(
                    color: _hasError ? BudgetMindColors.danger : BudgetMindColors.primary,
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
              ],
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: PinKeypad(
                      value: _code,
                      hasError: _hasError,
                      isBusy: _isBusy,
                      onChanged: _onChanged,
                      onCompleted: _onCompleted,
                    ),
                  ),
                ),
              ),
              if (_isBusy)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                ),
              TextButton(
                onPressed: (_secondsLeft > 0 || _isBusy) ? null : _resend,
                child: Text(
                  _secondsLeft > 0
                      ? 'Resend code in ${_secondsLeft}s'
                      : 'Resend code',
                  style: TextStyle(
                    color: _secondsLeft > 0
                        ? BudgetMindColors.textMuted
                        : BudgetMindColors.accent,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
