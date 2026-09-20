import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../config/constants.dart';
import '../../services/api_service.dart';
import '../../theme/theme.dart';

/// Gated entry to the admin console.
///
/// Reached by entering the admin address on the normal login screen, which
/// routes here instead of into the user app. All three factors are checked
/// server-side; this screen only collects them.
class AdminLoginScreen extends StatefulWidget {
  /// Pre-fills the email when we arrived here from the user login screen.
  final String? prefillEmail;

  const AdminLoginScreen({super.key, this.prefillEmail});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _otpController = TextEditingController();

  bool _obscurePassword = true;
  bool _isBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _emailController.text = widget.prefillEmail ?? AdminConfig.adminEmail;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final otp = _otpController.text.trim();

    if (email.isEmpty || password.isEmpty || otp.isEmpty) {
      setState(() => _error = 'Email, password and OTP are all required.');
      return;
    }

    setState(() {
      _isBusy = true;
      _error = null;
    });

    try {
      final result = await ApiService().adminLogin(
        email: email,
        password: password,
        otp: otp,
      );

      if (!mounted) return;

      if (result['success'] == true && result['token'] != null) {
        Navigator.of(context).pushReplacementNamed('/admin');
      } else {
        setState(() {
          _isBusy = false;
          _error = 'Invalid admin credentials.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        // The backend deliberately returns one uniform message so a failed
        // attempt never reveals which of the three factors was wrong.
        _error = 'Invalid admin credentials.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Admin Console'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _isBusy ? null : () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: BudgetMindColors.danger.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(Icons.admin_panel_settings_outlined,
                    size: 30, color: BudgetMindColors.danger),
              ),
              const SizedBox(height: 20),
              Text(
                'Administrator sign-in',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                'Restricted area. Every request is authorised server-side and '
                'each attempt is written to the audit log.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: BudgetMindColors.textMuted),
              ),
              const SizedBox(height: 28),

              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                enabled: !_isBusy,
                decoration: const InputDecoration(
                  labelText: 'Admin email',
                  prefixIcon: Icon(Icons.alternate_email, size: 20),
                ),
              ),
              const SizedBox(height: 16),

              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                enabled: !_isBusy,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline, size: 20),
                  suffixIcon: IconButton(
                    icon: Icon(
                        _obscurePassword ? Icons.visibility_off : Icons.visibility),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              TextField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                enabled: !_isBusy,
                maxLength: 8,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'OTP',
                  counterText: '',
                  prefixIcon: Icon(Icons.pin_outlined, size: 20),
                ),
                onSubmitted: (_) => _isBusy ? null : _handleLogin(),
              ),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: BudgetMindColors.danger.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: BudgetMindColors.danger.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          size: 18, color: BudgetMindColors.danger),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(
                              color: BudgetMindColors.danger, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isBusy ? null : _handleLogin,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: BudgetMindColors.primary,
                  ),
                  child: _isBusy
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Sign in to console'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
