import '../models/models.dart';

enum CoachMood {
  optimistic,
  caution,
  hustleAlert,
  nightPartyCheck,
  celebration,
  balling,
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
    final weekday = now.weekday;
    final isNight = hour >= 20 || hour < 4;
    final isWeekend = weekday == DateTime.friday || weekday == DateTime.saturday || weekday == DateTime.sunday;

    // 1. Check for Late Night / Weekend Entertainment Spending
    final recentNightOut = recentTransactions.take(5).any((tx) {
      final merchant = (tx.merchant ?? '').toLowerCase();
      final desc = (tx.description ?? '').toLowerCase();
      final cat = (tx.categoryName ?? '').toLowerCase();
      return merchant.contains('lounge') ||
          merchant.contains('pub') ||
          merchant.contains('bar') ||
          merchant.contains('wines') ||
          merchant.contains('spirits') ||
          merchant.contains('bistro') ||
          merchant.contains('club') ||
          cat.contains('dining') ||
          desc.contains('drinks') ||
          desc.contains('beer');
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

    // 2. Real-time today spend calculation
    final todaySpend = recentTransactions
        .where((t) =>
            (t.type == 'expense' || t.type == 'loan_repayment') &&
            t.transactionDate.year == now.year &&
            t.transactionDate.month == now.month &&
            t.transactionDate.day == now.day)
        .fold(0.0, (sum, t) => sum + t.amount);

    // 3. High Liquidity / Great Buffer Alert (e.g. 50k)
    if (totalBalance >= 30000.0) {
      return AiCoachInsight(
        title: 'Balance Iko Chonjo 🚀',
        message:
            'You have KES ${totalBalance.toStringAsFixed(0)} available liquidity! Strong runway. Protect this surplus and move excess cash to your SACCO or savings before lifestyle creep kicks in!',
        actionPrompt: 'Lock away a portion into your savings funding source.',
        mood: CoachMood.balling,
        shengTag: 'Solid Runway',
      );
    }

    // 4. Check Daily Spending Limit Exceeded
    if (currentCycle != null && currentCycle.budgetAmount > 0) {
      final daysRemaining = currentCycle.endDate.difference(now).inDays.clamp(1, 31);
      final remainingBudget = (currentCycle.budgetAmount + currentCycle.totalIncome - currentCycle.totalSpent).clamp(0.0, double.infinity);
      final dailyTarget = remainingBudget / daysRemaining;

      if (todaySpend > dailyTarget * 1.3 && dailyTarget > 0) {
        return AiCoachInsight(
          title: 'Daily Limit Exceeded ⚠️',
          message:
              'You\'ve spent KES ${todaySpend.toStringAsFixed(0)} today against a target of KES ${dailyTarget.toStringAsFixed(0)}. Chill kidogo tomorrow so you protect next week\'s budget.',
          actionPrompt: 'Aim for zero unessential expenses tomorrow.',
          mood: CoachMood.caution,
          shengTag: 'Hold The Line',
        );
      }

      // Check for low remaining budget
      if (remainingBudget < currentCycle.budgetAmount * 0.1 && totalBalance < 3000.0) {
        return const AiCoachInsight(
          title: 'Mambo Imechemka Kidogo 🔥',
          message:
              'You are almost running out of monthly budget! Come on, let\'s hustle harder tomorrow and cut unessential spend to survive the week.',
          actionPrompt: 'Lock down non-essential spend & push incoming revenues.',
          mood: CoachMood.hustleAlert,
          shengTag: 'Survival Mode',
        );
      }
    }

    // 5. Critical Low Liquidity (only if actually under 1500 KES)
    if (totalBalance < 1500.0) {
      return const AiCoachInsight(
        title: 'Low Liquidity Alert ⚡',
        message:
            'Available cash is under KES 1,500. Time to hustle harder, chase outstanding payments, and pause all luxury spend.',
        actionPrompt: 'Survive on essentials only until next inflow.',
        mood: CoachMood.hustleAlert,
        shengTag: 'Hustle Mode',
      );
    }

    // 6. Healthy Normal State
    return AiCoachInsight(
      title: 'Smart Money Habits 💼',
      message:
          'KES ${totalBalance.toStringAsFixed(0)} available. Keep tracking every shilling from M-Pesa to cash. Every coin you protect today compounds for tomorrow!',
      actionPrompt: 'Log or scan transactions right after payment.',
      mood: CoachMood.optimistic,
      shengTag: 'BudgetMind Coach',
    );
  }
}