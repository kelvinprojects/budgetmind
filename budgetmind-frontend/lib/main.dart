import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'theme/theme.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase initialization note: $e');
  }
  
  try {
    await ApiService().init();
  } catch (e) {
    debugPrint('ApiService initialization note: $e');
  }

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
  
  runApp(const BudgetMindApp());
}

class BudgetMindApp extends StatelessWidget {
  const BudgetMindApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => SyncService()),
        ChangeNotifierProvider(create: (_) => NotificationParserService()),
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
        },
      ),
    );
  }
}
