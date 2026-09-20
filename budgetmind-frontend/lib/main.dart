import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'theme/theme.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'services/biometric_service.dart';
import 'services/sync_service.dart';
import 'services/notification_parser_service.dart';
import 'providers/account_provider.dart';
import 'providers/transaction_provider.dart';
import 'providers/budget_provider.dart';
import 'providers/category_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/main_navigation_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/pin_setup_screen.dart';
import 'screens/auth/pin_verify_screen.dart';
import 'screens/auth/otp_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/home/dashboard_screen.dart';
import 'screens/accounts/accounts_screen.dart';
import 'screens/accounts/add_edit_account_screen.dart';
import 'screens/transactions/transactions_screen.dart';
import 'screens/transactions/add_edit_transaction_screen.dart';
import 'screens/transactions/raw_message_parser_screen.dart';
import 'screens/budgets/budgets_screen.dart';
import 'screens/budgets/add_edit_budget_screen.dart';
import 'screens/statements/statements_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/categories/categories_screen.dart';
import 'screens/admin/admin_login_screen.dart';
import 'screens/admin/admin_dashboard_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase has to finish before the first frame, because the splash screen
  // reads the auth state immediately. It is the only blocking await.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase initialization note: $e');
  }

  // ApiService only wires up Dio and opens SharedPreferences - microseconds,
  // and every screen assumes it is ready, so it stays inline.
  try {
    await ApiService().init();
  } catch (e) {
    debugPrint('ApiService initialization note: $e');
  }

  runApp(const BudgetMindApp());

  // Everything below can take seconds (disk I/O, platform channels, a network
  // round trip that may time out at 30s). Running it after runApp() means the
  // first frame is not held hostage to any of it.
  _initInBackground();
}

/// Deferred start-up work. Each step is isolated so one failure cannot stop
/// the others, and none of it blocks the UI.
void _initInBackground() {
  Future.microtask(() async {
    try {
      await SyncService().init();
    } catch (e) {
      debugPrint('SyncService initialization note: $e');
    }

    try {
      await NotificationParserService().init();
    } catch (e) {
      debugPrint('Notification service initialization note: $e');
    }

    try {
      await BiometricService().refresh();
    } catch (e) {
      debugPrint('Biometric service initialization note: $e');
    }
  });
}

class BudgetMindApp extends StatelessWidget {
  const BudgetMindApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),

        // SyncService, NotificationParserService and BiometricService are
        // singletons initialised in _initInBackground(). Using `.value` here
        // hands the provider the existing instance instead of constructing a
        // second one, which previously caused double initialisation.
        ChangeNotifierProvider<SyncService>.value(value: SyncService()),
        ChangeNotifierProvider<NotificationParserService>.value(
          value: NotificationParserService(),
        ),
        ChangeNotifierProvider<BiometricService>.value(value: BiometricService()),

        ChangeNotifierProvider(create: (_) => AccountProvider()),
        ChangeNotifierProvider(create: (_) => TransactionProvider()),
        ChangeNotifierProvider(create: (_) => BudgetProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
      ],
      child: MaterialApp(
        title: 'Budget Mind',
        debugShowCheckedModeBanner: false,
        theme: BudgetMindTheme.darkTheme(),
        darkTheme: BudgetMindTheme.darkTheme(),
        themeMode: ThemeMode.dark,
        home: const SplashScreen(),
        routes: {
          '/login': (_) => const LoginScreen(),
          '/register': (_) => const RegisterScreen(),
          '/pin-setup': (_) => const PinSetupScreen(),
          '/pin-verify': (_) => const PinVerifyScreen(),
          '/otp': (_) => const OtpScreen(),
          '/onboarding': (_) => const OnboardingScreen(),
          '/home': (_) => const MainNavigationScreen(initialIndex: 0),
          '/dashboard': (_) => const DashboardScreen(),
          '/accounts': (_) => const AccountsScreen(),
          '/add-account': (_) => const AddEditAccountScreen(),
          '/transactions': (_) => const TransactionsScreen(),
          '/add-transaction': (_) => const AddEditTransactionScreen(),
          '/parse-message': (_) => const RawMessageParserScreen(),
          '/budgets': (_) => const BudgetsScreen(),
          '/setup-budget': (_) => const AddEditBudgetScreen(),
          '/statements': (_) => const StatementsScreen(),
          '/profile': (_) => const ProfileScreen(),
          '/categories': (_) => const CategoriesScreen(),
          '/admin-login': (_) => const AdminLoginScreen(),
          '/admin': (_) => const AdminDashboardScreen(),
        },
      ),
    );
  }
}
