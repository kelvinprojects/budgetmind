/// API Configuration
class ApiConfig {
  static const String baseUrl = 'https://budgetmind-fzyc.onrender.com/api';

  // Endpoints
  static const String authRegister = '/auth/register';
  static const String authLogin = '/auth/login';
  static const String authMe = '/auth/me';
  
  static const String accounts = '/accounts';
  static const String transactions = '/transactions';
  static const String budget = '/budget';
  static const String categories = '/categories';
  
  static const Duration timeout = Duration(seconds: 30);
  
  // Storage Keys
  static const String tokenKey = 'budgetmind_token';
  static const String userKey = 'budgetmind_user';
  static const String refreshTokenKey = 'budgetmind_refresh_token';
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
