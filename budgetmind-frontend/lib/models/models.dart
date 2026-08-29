import 'dart:convert';
import 'package:equatable/equatable.dart';

class User extends Equatable {
  final String id;
  final String email;
  final String fullName;
  final String phoneNumber;
  final String preferredCurrency;

  const User({
    required this.id,
    required this.email,
    required this.fullName,
    required this.phoneNumber,
    this.preferredCurrency = 'KES',
  });

  String get firstName {
    if (fullName.trim().isEmpty) return 'there';
    return fullName.trim().split(' ').first;
  }

  User copyWith({
    String? id,
    String? email,
    String? fullName,
    String? phoneNumber,
    String? preferredCurrency,
  }) {
    return User(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      preferredCurrency: preferredCurrency ?? this.preferredCurrency,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'email': email,
      'fullName': fullName,
      'phoneNumber': phoneNumber,
      'preferredCurrency': preferredCurrency,
    };
  }

  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'] ?? '',
      email: map['email'] ?? '',
      fullName: map['full_name'] ?? map['fullName'] ?? '',
      phoneNumber: map['phone_number'] ?? map['phoneNumber'] ?? '',
      preferredCurrency: map['preferred_currency'] ?? map['preferredCurrency'] ?? 'KES',
    );
  }

  String toJson() => json.encode(toMap());

  factory User.fromJson(String source) => User.fromMap(json.decode(source));

  @override
  List<Object?> get props => [id, email, fullName, phoneNumber, preferredCurrency];
}

class Account extends Equatable {
  final String id;
  final String userId;
  final String name;
  final String type;
  final double startingBalance;
  final double currentBalance;
  final bool isFavorite;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Account({
    required this.id,
    required this.userId,
    required this.name,
    required this.type,
    required this.startingBalance,
    required this.currentBalance,
    this.isFavorite = false,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  double get balanceChange => currentBalance - startingBalance;

  Account copyWith({
    String? id,
    String? userId,
    String? name,
    String? type,
    double? startingBalance,
    double? currentBalance,
    bool? isFavorite,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Account(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      type: type ?? this.type,
      startingBalance: startingBalance ?? this.startingBalance,
      currentBalance: currentBalance ?? this.currentBalance,
      isFavorite: isFavorite ?? this.isFavorite,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      'type': type,
      'starting_balance': startingBalance,
      'current_balance': currentBalance,
      'is_favorite': isFavorite,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory Account.fromMap(Map<String, dynamic> map) {
    return Account(
      id: map['id'] ?? '',
      userId: map['user_id'] ?? map['userId'] ?? '',
      name: map['name'] ?? '',
      type: map['type'] ?? '',
      startingBalance: (map['starting_balance'] ?? map['startingBalance'] ?? 0).toDouble(),
      currentBalance: (map['current_balance'] ?? map['currentBalance'] ?? map['balance'] ?? 0).toDouble(),
      isFavorite: map['is_favorite'] == true || map['isFavorite'] == true,
      isActive: map['is_active'] ?? map['isActive'] ?? true,
      createdAt: map['created_at'] != null ? DateTime.parse(map['created_at']) : DateTime.now(),
      updatedAt: map['updated_at'] != null ? DateTime.parse(map['updated_at']) : DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [id, userId, name, type, currentBalance, isFavorite];
}

class Transaction extends Equatable {
  final String id;
  final String userId;
  final String type; // income, expense, transfer, loan_received, loan_repayment
  final double amount;
  final String? fromAccountId;
  final String? toAccountId;
  final String? categoryId;
  final String? categoryName;
  final String? mindsetTagId;
  final String? mindsetName;
  final String status; // pending, confirmed
  final String? merchant;
  final String? description;
  final DateTime transactionDate;
  final String? recurringTemplateId;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Transaction({
    required this.id,
    required this.userId,
    required this.type,
    required this.amount,
    this.fromAccountId,
    this.toAccountId,
    this.categoryId,
    this.categoryName,
    this.mindsetTagId,
    this.mindsetName,
    required this.status,
    this.merchant,
    this.description,
    required this.transactionDate,
    this.recurringTemplateId,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPending => status == 'pending';
  bool get isConfirmed => status == 'confirmed';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'type': type,
      'amount': amount,
      'from_account_id': fromAccountId,
      'to_account_id': toAccountId,
      'category_id': categoryId,
      'mindset_tag_id': mindsetTagId,
      'status': status,
      'merchant': merchant,
      'description': description,
      'transaction_date': transactionDate.toIso8601String(),
      'recurring_template_id': recurringTemplateId,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory Transaction.fromMap(Map<String, dynamic> map) {
    return Transaction(
      id: map['id'] ?? '',
      userId: map['user_id'] ?? map['userId'] ?? '',
      type: map['type'] ?? '',
      amount: (map['amount'] ?? 0).toDouble(),
      fromAccountId: map['from_account_id'] ?? map['fromAccountId'],
      toAccountId: map['to_account_id'] ?? map['toAccountId'],
      categoryId: map['category_id'] ?? map['categoryId'],
      categoryName: map['category_name'] ?? map['categoryName'],
      mindsetTagId: map['mindset_tag_id'] ?? map['mindsetTagId'],
      mindsetName: map['mindset_name'] ?? map['mindsetName'],
      status: map['status'] ?? 'confirmed',
      merchant: map['merchant'],
      description: map['description'],
      transactionDate: map['transaction_date'] != null
          ? DateTime.parse(map['transaction_date'])
          : (map['transactionDate'] != null
              ? DateTime.parse(map['transactionDate'])
              : DateTime.now()),
      recurringTemplateId: map['recurring_template_id'] ?? map['recurringTemplateId'],
      createdAt: map['created_at'] != null ? DateTime.parse(map['created_at']) : DateTime.now(),
      updatedAt: map['updated_at'] != null ? DateTime.parse(map['updated_at']) : DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [id, type, amount, status];
}

class BudgetCycle extends Equatable {
  final String id;
  final String userId;
  final DateTime startDate;
  final DateTime endDate;
  final double budgetAmount;
  final String paydayRule;
  final String status;
  final double totalSpent;
  final double totalIncome;
  final double remaining;
  final int daysTotal;
  final int daysLeft;
  final double dailyTarget;
  final DateTime createdAt;
  final DateTime updatedAt;

  const BudgetCycle({
    required this.id,
    required this.userId,
    required this.startDate,
    required this.endDate,
    required this.budgetAmount,
    required this.paydayRule,
    this.status = 'active',
    this.totalSpent = 0,
    this.totalIncome = 0,
    this.remaining = 0,
    this.daysTotal = 0,
    this.daysLeft = 0,
    this.dailyTarget = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  double get effectiveBudget => budgetAmount + totalIncome;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'start_date': startDate.toIso8601String(),
      'end_date': endDate.toIso8601String(),
      'budget_amount': budgetAmount,
      'payday_rule': paydayRule,
      'status': status,
      'total_spent': totalSpent,
      'total_income': totalIncome,
      'remaining': remaining,
      'days_total': daysTotal,
      'days_left': daysLeft,
      'daily_target': dailyTarget,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory BudgetCycle.fromMap(Map<String, dynamic> map) {
    final bAmount = (map['budget_amount'] ?? map['budgetAmount'] ?? 0).toDouble();
    final spent = (map['total_spent'] ?? map['totalSpent'] ?? 0).toDouble();
    final income = (map['total_income'] ?? map['totalIncome'] ?? 0).toDouble();
    final rem = map['remaining'] != null
        ? (map['remaining']).toDouble()
        : (bAmount + income - spent);

    return BudgetCycle(
      id: map['id'] ?? '',
      userId: map['user_id'] ?? map['userId'] ?? '',
      startDate: map['start_date'] != null
          ? DateTime.parse(map['start_date'])
          : (map['startDate'] != null ? DateTime.parse(map['startDate']) : DateTime.now()),
      endDate: map['end_date'] != null
          ? DateTime.parse(map['end_date'])
          : (map['endDate'] != null ? DateTime.parse(map['endDate']) : DateTime.now()),
      budgetAmount: bAmount,
      paydayRule: map['payday_rule'] ?? map['paydayRule'] ?? '',
      status: map['status'] ?? 'active',
      totalSpent: spent,
      totalIncome: income,
      remaining: rem,
      daysTotal: (map['days_total'] ?? map['daysTotal'] ?? 0).toInt(),
      daysLeft: (map['days_left'] ?? map['daysLeft'] ?? 0).toInt(),
      dailyTarget: (map['daily_target'] ?? map['dailyTarget'] ?? 0).toDouble(),
      createdAt: map['created_at'] != null ? DateTime.parse(map['created_at']) : DateTime.now(),
      updatedAt: map['updated_at'] != null ? DateTime.parse(map['updated_at']) : DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [id, userId, budgetAmount, totalIncome, totalSpent];
}

class Category extends Equatable {
  final String id;
  final String userId;
  final String name;
  final bool custom;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Category({
    required this.id,
    required this.userId,
    required this.name,
    this.custom = false,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      'custom': custom,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory Category.fromMap(Map<String, dynamic> map) {
    return Category(
      id: map['id'] ?? '',
      userId: map['user_id'] ?? map['userId'] ?? '',
      name: map['name'] ?? '',
      custom: map['custom'] ?? false,
      createdAt: map['created_at'] != null ? DateTime.parse(map['created_at']) : DateTime.now(),
      updatedAt: map['updated_at'] != null ? DateTime.parse(map['updated_at']) : DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [id, name];
}
