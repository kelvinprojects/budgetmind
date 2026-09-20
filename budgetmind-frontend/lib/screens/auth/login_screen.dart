import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../config/constants.dart';
import '../../services/auth_service.dart';
import '../../services/api_service.dart';
import '../../theme/theme.dart';
import '../admin/admin_login_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = true;

  @override
  void initState() {
    super.initState();
    _loadSavedEmail();
  }

  Future<void> _loadSavedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    final savedEmail = prefs.getString('remembered_email');
    final remember = prefs.getBool('remember_me') ?? true;
    if (savedEmail != null && savedEmail.isNotEmpty && remember) {
      setState(() {
        _emailController.text = savedEmail;
        _rememberMe = remember;
      });
    }
  }

  Future<void> _saveRememberMePreference(String email) async {
    final prefs = await SharedPreferences.getInstance();
    if (_rememberMe) {
      await prefs.setString('remembered_email', email);
      await prefs.setBool('remember_me', true);
    } else {
      await prefs.remove('remembered_email');
      await prefs.setBool('remember_me', false);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your email')),
      );
      return;
    }

    // The admin console has its own credential store and does not go through
    // Firebase at all, so route there before touching Firebase auth.
    if (AdminConfig.isAdminEmail(email)) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => AdminLoginScreen(prefillEmail: email)),
      );
      return;
    }

    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both your email and password')),
      );
      return;
    }

    final authService = context.read<AuthService>();

    final idToken = await authService.signInWithEmail(
      email: email,
      password: password,
    );

    if (mounted && idToken != null) {
      try {
        final apiService = ApiService();
        final result = await apiService.login(idToken);
        if (result['token'] != null) {
          await apiService.saveToken(result['token']);
        }
        await _saveRememberMePreference(email);

        // The login response tells us whether a PIN already exists, so the
        // client can pick the right gate without a second round trip.
        final requiresSetup = result['requiresPinSetup'] == true;
        await apiService.setHasPinCached(!requiresSetup);

        if (mounted) {
          Navigator.of(context).pushNamedAndRemoveUntil(
            requiresSetup ? '/pin-setup' : '/pin-verify',
            (route) => false,
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Authentication error: $e'),
              backgroundColor: BudgetMindColors.danger,
            ),
          );
        }
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authService.error ?? 'Invalid email or password. Please check your credentials.'),
          backgroundColor: BudgetMindColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 36),
              Text(
                'Welcome Back',
                style: Theme.of(context).textTheme.displayMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Sign in to your BudgetMind account',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: BudgetMindColors.textMuted,
                ),
              ),
              const SizedBox(height: 36),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  hintText: 'your@email.com',
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Password',
                  hintText: 'Enter your password',
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Remember Me Checkbox
              Row(
                children: [
                  Checkbox(
                    value: _rememberMe,
                    activeColor: BudgetMindColors.primary,
                    onChanged: (val) => setState(() => _rememberMe = val ?? true),
                  ),
                  const Text('Remember my login info', style: TextStyle(fontSize: 13)),
                ],
              ),
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: Consumer<AuthService>(
                  builder: (context, authService, _) {
                    return ElevatedButton(
                      onPressed: authService.isLoading ? null : _handleLogin,
                      child: authService.isLoading
                          ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                          : const Text('Sign In'),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pushNamed('/register'),
                  child: Text(
                    'Don\'t have an account? Sign up',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: BudgetMindColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
