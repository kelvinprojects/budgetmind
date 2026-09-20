/// API Configuration
class ApiConfig {
  static const String baseUrl = 'https://budgetmind-fzyc.onrender.com/api';

  // Endpoints
  static const String authRegister = '/auth/register';
  static const String authLogin = '/auth/login';
  static const String authMe = '/auth/me';
  static const String authProfile = '/auth/profile';

  // Secondary auth (app PIN + OTP)
  static const String pinStatus = '/auth/pin/status';
  static const String pinSetup = '/auth/pin/setup';
  static const String pinVerify = '/auth/pin/verify';
  static const String pinReset = '/auth/pin/reset';
  static const String otpSend = '/auth/otp/send';
  static const String otpVerify = '/auth/otp/verify';

  static const String accounts = '/accounts';
  static const String transactions = '/transactions';
  static const String budget = '/budget';
  static const String categories = '/categories';

  // Admin console
  static const String adminLogin = '/admin/login';
  static const String adminMe = '/admin/me';
  static const String adminStats = '/admin/stats';
  static const String adminUsers = '/admin/users';
  static const String adminTransactions = '/admin/transactions';
  static const String adminReports = '/admin/reports';
  static const String adminCredentials = '/admin/credentials';

  static const Duration timeout = Duration(seconds: 30);

  // Storage Keys
  static const String tokenKey = 'budgetmind_token';
  static const String userKey = 'budgetmind_user';
  static const String refreshTokenKey = 'budgetmind_refresh_token';
  static const String adminTokenKey = 'budgetmind_admin_token';

  // Local-only flags
  static const String biometricEnabledKey = 'budgetmind_biometric_enabled';
  static const String biometricPromptDismissedKey = 'budgetmind_biometric_prompt_dismissed';
  static const String hasPinKey = 'budgetmind_has_pin';
  static const String lastUnlockKey = 'budgetmind_last_unlock_ms';
}

/// The admin console is reached by signing in with this address. It is only a
/// routing hint - every admin request is still authorised server-side.
class AdminConfig {
  static const String adminEmail = 'admin@admin.com';

  static bool isAdminEmail(String email) =>
      email.trim().toLowerCase() == adminEmail;
}

// Account Types
class AccountType {
  static const String mpesa = 'mpesa';
  static const String bank = 'bank';
  static const String cash = 'cash';
  static const String savings = 'savings';
  static const String investment = 'investment';
  static const String business = 'business';
  
  static String displayName(String type) {
    final names = {
      mpesa: 'M-Pesa',
      bank: 'Bank Account',
      cash: 'Cash Wallet',
      savings: 'Savings',
      investment: 'Investment',
      business: 'Business',
    };
    return names[type] ?? type;
  }
}

// Transaction Types
class TransactionType {
  static const String income = 'income';
  static const String expense = 'expense';
  static const String transfer = 'transfer';
  static const String loanReceived = 'loan_received';
  static const String loanRepayment = 'loan_repayment';
  
  static String displayName(String type) {
    final names = {
      income: 'Income',
      expense: 'Expense',
      transfer: 'Transfer',
      loanReceived: 'Loan Received',
      loanRepayment: 'Loan Repayment',
    };
    return names[type] ?? type;
  }
}

// Transaction Status
class TransactionStatus {
  static const String pending = 'pending';
  static const String confirmed = 'confirmed';
  
  static String displayName(String status) {
    return status == pending ? 'Pending' : 'Confirmed';
  }
}
