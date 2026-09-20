import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/theme.dart';
import '../models/models.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  String? _greeting;
  late AnimationController _animController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeInOut,
    );
    _animController.forward();
    _checkAuth();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _checkAuth() async {
    final apiService = ApiService();
    final hasToken = await apiService.hasToken();
    User? cachedUser;

    if (hasToken) {
      cachedUser = await apiService.getCachedUser();
      if (cachedUser != null && mounted) {
        setState(() {
          _greeting = 'Hey ${cachedUser?.displayHandle ?? 'there'} 👋';
        });
      }

      // Quick background fetch to refresh cache if online
      apiService.getCurrentUser().then((user) {
        if (mounted && _greeting == null) {
          setState(() {
            _greeting = 'Hey ${user.displayHandle} 👋';
          });
        }
      }).catchError((_) {});
    }

    // Trimmed from 1800ms. Long enough for the logo to land, short enough that
    // the splash never feels like a loading screen.
    await Future.delayed(const Duration(milliseconds: 500));

    if (!mounted) return;

    if (!hasToken) {
      Navigator.of(context).pushReplacementNamed('/login');
      return;
    }

    Navigator.of(context).pushReplacementNamed(await _routeForSession());
  }

  /// Decides where a signed-in user lands: straight into the app, the PIN
  /// unlock gate, or first-run PIN creation.
  ///
  /// The server is the source of truth for whether a PIN exists, but it may be
  /// unreachable on a cold start, so a locally cached flag is the fallback. If
  /// neither is available we let the user in rather than locking them out of
  /// their own data behind a PIN we cannot confirm.
  Future<String> _routeForSession() async {
    final apiService = ApiService();

    bool? hasPin;
    try {
      final status = await apiService.getPinStatus();
      hasPin = status['hasPin'];
      await apiService.setHasPinCached(hasPin ?? false);
    } catch (_) {
      hasPin = await apiService.getHasPinCached();
    }

    if (hasPin == null) return '/home';
    return hasPin ? '/pin-verify' : '/pin-setup';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              BudgetMindColors.bgDark,
              Color(0xFF0F261D),
              BudgetMindColors.bgDark,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Center(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [BudgetMindColors.primary, BudgetMindColors.accent],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: BudgetMindColors.primary.withOpacity(0.4),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Text(
                        '💰',
                        style: TextStyle(fontSize: 44),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  if (_greeting != null) ...[
                    Text(
                      _greeting!,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.5,
                          ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Setting up your financial snapshot...',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: BudgetMindColors.textMuted,
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ] else ...[
                    Text(
                      'BudgetMind',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.5,
                          ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Personal Finance for Kenya',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: BudgetMindColors.textMuted,
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 56),
                  const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(BudgetMindColors.primary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
