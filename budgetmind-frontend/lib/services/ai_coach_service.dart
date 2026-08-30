import '../models/models.dart';

enum CoachMood {
  optimistic,
  caution,
  hustleAlert,
  nightPartyCheck,
  celebration,
}

class AiCoachInsight {
  final String title;
  final String message;
  final String actionPrompt;
  final CoachMood mood;
  final String shengTag;

  const AiCoachInsight({
    required this.title,
    required this.message,
    required this.actionPrompt,
    required this.mood,
    required this.shengTag,
  });
}

class AiCoachService {
  static final AiCoachService _instance = AiCoachService._internal();
  factory AiCoachService() => _instance;
  AiCoachService._internal();

  AiCoachInsight generateInsight({
    required double totalBalance,
    required BudgetCycle? currentCycle,
    required List<Transaction> recentTransactions,
  }) {
    final now = DateTime.now();
    final hour = now.hour;
    final weekday = now.weekday; // 1 = Monday, 5 = Friday, 6 = Saturday, 7 = Sunday
    final isNight = hour >= 20 || hour < 4;
    final isWeekend = weekday == DateTime.friday || weekday == DateTime.saturday || weekday == DateTime.sunday;

    // 1. Check for Late Night / Weekend Entertainment Spending
    final recentNightOut = recentTransactions.take(5).any((tx) {
      final merchant = (tx.merchant ?? '').toLowerCase();
      final desc = (tx.description ?? '').toLowerCase();
      final cat = (tx.categoryName ?? '').toLowerCase();
      final isNightMerchant = merchant.contains('lounge') ||
          merchant.contains('pub') ||
          merchant.contains('bar') ||
          merchant.contains('wines') ||
          merchant.contains('spirits') ||
          merchant.contains('bistro') ||
          merchant.contains('club') ||
          cat.contains('dining') ||
          desc.contains('drinks') ||
          desc.contains('beer');
      return isNightMerchant;
    });

    if (isNight && (isWeekend || recentNightOut)) {
      return const AiCoachInsight(
        title: 'Sherehe Warning 🍻',
        message:
            'Wassup Bazenga! Spending at this hour adds up very fast. Enjoy the night but protect tomorrow\'s fare, tokens & rent!',
        actionPrompt: 'Check your available balance before ordering another round.',
        mood: CoachMood.nightPartyCheck,
        shengTag: 'Stay Grounded',
      );
    }

    // 2. Check for "Almost Broke" / Low Balance Emergency
    final hasBudget = currentCycle != null && currentCycle.budgetAmount > 0;
    final double budgetAmount = hasBudget ? currentCycle.budgetAmount : 10000.0;
    final double spentSoFar = hasBudget ? currentCycle.totalSpent : 0.0;
    final double remainingBudget = (budgetAmount - spentSoFar).clamp(0.0, double.infinity);

    if (totalBalance < 1500.0 || (hasBudget && remainingBudget < budgetAmount * 0.15)) {
      return const AiCoachInsight(
        title: 'Mambo Imechemka Kidogo 🔥',
        message:
            'You are almost running out of liquidity! Come on, let\'s hustle harder tomorrow and cut all unessential spending to survive the week.',
        actionPrompt: 'Lock down non-essential spend & push incoming revenues.',
        mood: CoachMood.hustleAlert,
        shengTag: 'Survival Mode',
      );
    }

    // 3. Check Daily Spending Target Overrun
    if (currentCycle != null) {
      final daysRemaining = currentCycle.endDate.difference(now).inDays.clamp(1, 31);
      final dailyTarget = remainingBudget / daysRemaining;

      // Calculate today's spend
      final todaySpend = recentTransactions
          .where((t) =>
              (t.type == 'expense' || t.type == 'loan_repayment') &&
              t.transactionDate.year == now.year &&
              t.transactionDate.month == now.month &&
              t.transactionDate.day == now.day)
          .fold(0.0, (sum, t) => sum + t.amount);

      if (todaySpend > dailyTarget * 1.5 && dailyTarget > 0) {
        return AiCoachInsight(
          title: 'Daily Spend Limit Exceeded ⚠️',
          message:
              'You\'ve spent KES ${todaySpend.toStringAsFixed(0)} today against a target of KES ${dailyTarget.toStringAsFixed(0)}. Chill kidogo tomorrow so you don\'t eat into next week\'s budget.',
          actionPrompt: 'Target KES 0 unnecessary expenses tomorrow.',
          mood: CoachMood.caution,
          shengTag: 'Hold The Line',
        );
      }

      if (daysRemaining <= 5 && remainingBudget > budgetAmount * 0.2) {
        return AiCoachInsight(
          title: 'Payday In Sight 🎯',
          message:
              '$daysRemaining days to the next payday cycle! You have KES ${remainingBudget.toStringAsFixed(0)} left. Unga bado iko kwa meza, stay disciplined!',
          actionPrompt: 'Put any surplus into your savings or SACCO account.',
          mood: CoachMood.celebration,
          shengTag: 'Winning Streak',
        );
      }
    }

    // 4. Default Positive Kenyan Street Smart Coach
    return const AiCoachInsight(
      title: 'Smart Money Habits 💼',
      message:
          'Track every shilling from M-Pesa to cash. Every coin you protect today builds your financial independence tomorrow!',
      actionPrompt: 'Log or scan your transactions right after payment.',
      mood: CoachMood.optimistic,
      shengTag: 'BudgetMind Coach',
    );
  }
}
