import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/account_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../providers/budget_provider.dart';
import '../../services/notification_parser_service.dart';
import '../../services/sync_service.dart';
import '../../services/ai_coach_service.dart';
import '../../widgets/make_payment_bottom_sheet.dart';
import '../../theme/theme.dart';
import '../transactions/add_edit_transaction_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAllData();
      NotificationParserService().checkPermission();
    });
  }

  Future<void> _refreshAllData() async {
    await SyncService().syncAll();
    if (!mounted) return;
    await Future.wait([
      context.read<AccountProvider>().fetchSummary(),
      context.read<BudgetProvider>().fetchCurrentCycle(),
      context.read<TransactionProvider>().fetchTransactions(),
      context.read<CategoryProvider>().fetchCategories(),
    ]);
  }

  Widget _buildMeshBackdrop() {
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-0.8, -0.6),
          colors: [
            BudgetMindColors.primary.withOpacity(0.18),
            Colors.transparent,
          ],
          radius: 0.8,
        ),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                BudgetMindColors.bgBase.withOpacity(0.94),
                BudgetMindColors.bgBase.withOpacity(0.98),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassCard({required Widget child, VoidCallback? onTap}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            decoration: BoxDecoration(
              color: BudgetMindColors.surface.withOpacity(0.66),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Colors.white.withOpacity(0.08),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildQuickAction({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: BudgetMindColors.surface.withOpacity(0.6),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.06)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  IconData _getAccountIcon(String type) {
    switch (type.toLowerCase()) {
      case 'mpesa':
        return Icons.phone_android;
      case 'bank':
        return Icons.account_balance;
      case 'cash':
        return Icons.payments;
      case 'savings':
      case 'sacco':
        return Icons.savings;
      case 'investment':
        return Icons.trending_up;
      case 'business':
        return Icons.store;
      default:
        return Icons.account_balance_wallet;
    }
  }

  Color _getAccountColor(String type) {
    switch (type.toLowerCase()) {
      case 'mpesa':
        return const Color(0xFF4CAF50);
      case 'bank':
        return const Color(0xFF2196F3);
      case 'savings':
      case 'sacco':
        return BudgetMindColors.accent;
      case 'investment':
        return const Color(0xFF9C27B0);
      case 'business':
        return const Color(0xFFFF9800);
      default:
        return BudgetMindColors.primary;
    }
  }

  Color _getTransactionTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'expense':
      case 'loan_repayment':
        return BudgetMindColors.danger;
      case 'income':
      case 'loan_received':
        return BudgetMindColors.primary;
      case 'transfer':
        return BudgetMindColors.info;
      default:
        return BudgetMindColors.textMuted;
    }
  }

  IconData _getTransactionTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'expense':
        return Icons.arrow_upward;
      case 'income':
        return Icons.arrow_downward;
      case 'transfer':
        return Icons.swap_horiz;
      default:
        return Icons.receipt;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BudgetMind'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.sms_outlined),
            tooltip: 'Parse SMS / Message',
            onPressed: () => Navigator.of(context).pushNamed('/parse-message'),
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: 'Statements (PDF)',
            onPressed: () => Navigator.of(context).pushNamed('/statements'),
          ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profile & Settings',
            onPressed: () => Navigator.of(context).pushNamed('/profile'),
          ),
        ],
      ),
      body: Stack(
        children: [
          _buildMeshBackdrop(),
          RefreshIndicator(
            onRefresh: _refreshAllData,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // SECTION 1: Aggregate Total Balance Hero Card
                  Consumer<AccountProvider>(
                    builder: (context, accountProvider, _) {
                      final totalBalance = accountProvider.totalBalance;
                      final accounts = accountProvider.accounts;

                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFF1F352B),
                              Color(0xFF14241C),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: BudgetMindColors.primary.withOpacity(0.35),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.3),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'TOTAL NET BALANCE',
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                        color: BudgetMindColors.primary,
                                        letterSpacing: 1.3,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                InkWell(
                                  onTap: () => Navigator.of(context).pushNamed('/accounts'),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: BudgetMindColors.primary.withOpacity(0.18),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '${accounts.length} Sources',
                                          style: const TextStyle(
                                            color: BudgetMindColors.primary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(Icons.arrow_forward_ios, size: 10, color: BudgetMindColors.primary),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'KES ${totalBalance.toStringAsFixed(2)}',
                              style: BudgetMindTheme.dataStyle.copyWith(
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Single pooled view of your M-Pesa, bank accounts, and cash wallets',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: BudgetMindColors.textMuted,
                                  ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  // Funding Sources Horizontal Breakdown
                  Consumer<AccountProvider>(
                    builder: (context, accountProvider, _) {
                      final accounts = accountProvider.accounts;
                      if (accounts.isEmpty) return const SizedBox.shrink();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Funding Sources Breakdown',
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white70,
                                    ),
                              ),
                              GestureDetector(
                                onTap: () => Navigator.of(context).pushNamed('/accounts'),
                                child: const Text(
                                  'Manage',
                                  style: TextStyle(color: BudgetMindColors.primary, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 84,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: accounts.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                final acc = accounts[index];
                                final icon = _getAccountIcon(acc.type);
                                final color = _getAccountColor(acc.type);

                                return InkWell(
                                  onTap: () => Navigator.of(context).pushNamed('/accounts'),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    width: 170,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: BudgetMindColors.surface.withOpacity(0.7),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: acc.isFavorite
                                            ? Colors.amber.withOpacity(0.4)
                                            : Colors.white.withOpacity(0.06),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(icon, size: 14, color: color),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                acc.name,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.white,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (acc.isFavorite)
                                              const Icon(Icons.star, size: 12, color: Colors.amber),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'KES ${acc.currentBalance.toStringAsFixed(0)}',
                                          style: BudgetMindTheme.dataStyle.copyWith(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: BudgetMindColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      );
                    },
                  ),

                  // SECTION 5: Notification & SMS Auto-Detection Activation Banner (if on Android and not granted)
                  AnimatedBuilder(
                    animation: NotificationParserService(),
                    builder: (context, _) {
                      final service = NotificationParserService();
                      if (!service.isAndroid || service.hasPermission) {
                        return const SizedBox.shrink();
                      }
                      return Container(
                        margin: const EdgeInsets.only(bottom: 20),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1B2D22),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: BudgetMindColors.primary.withOpacity(0.4)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: BudgetMindColors.primary.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.notifications_active, color: BudgetMindColors.primary, size: 20),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Enable M-Pesa Auto-Detection',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Allow BudgetMind to auto-read M-Pesa SMS & notifications to audit balances.',
                                    style: TextStyle(fontSize: 11, color: BudgetMindColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: BudgetMindColors.primary,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                              onPressed: () => service.requestPermission(),
                              child: const Text('Enable', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  // Notification Auto-Detection Suggestion Banner (if any detected)
                  AnimatedBuilder(
                    animation: NotificationParserService(),
                    builder: (context, _) {
                      final service = NotificationParserService();
                      final suggestions = service.pendingSuggestions;
                      if (suggestions.isEmpty) return const SizedBox.shrink();

                      final first = suggestions.first;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 20),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFF2A2415),
                              Color(0xFF1E1A10),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.amber.withOpacity(0.4)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(Icons.notifications_active, color: Colors.amber, size: 18),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'New Transaction Detected (Android)',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.amber,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        'Ref: ${first.referenceCode}',
                                        style: const TextStyle(fontSize: 11, color: BudgetMindColors.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 18, color: BudgetMindColors.textMuted),
                                  onPressed: () => service.dismissSuggestion(first.id),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '${first.type.toUpperCase()}: KES ${first.amount.toStringAsFixed(2)} - ${first.merchantOrSender}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Colors.white),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () => service.dismissSuggestion(first.id),
                                  child: const Text('Dismiss', style: TextStyle(color: BudgetMindColors.textMuted)),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.amber,
                                    foregroundColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  ),
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => AddEditTransactionScreen(initialSuggestion: first),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.check, size: 16),
                                  label: const Text('Review & Save', style: TextStyle(fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  // AI Street Smart Financial Coach Card
                  Consumer3<AccountProvider, BudgetProvider, TransactionProvider>(
                    builder: (context, accProvider, budgetProvider, txProvider, _) {
                      final insight = AiCoachService().generateInsight(
                        totalBalance: accProvider.totalBalance,
                        currentCycle: budgetProvider.currentCycle,
                        recentTransactions: txProvider.transactions,
                      );

                      Color coachColor;
                      IconData coachIcon;
                      switch (insight.mood) {
                        case CoachMood.nightPartyCheck:
                          coachColor = Colors.amber;
                          coachIcon = Icons.nightlife;
                          break;
                        case CoachMood.hustleAlert:
                          coachColor = BudgetMindColors.danger;
                          coachIcon = Icons.local_fire_department;
                          break;
                        case CoachMood.caution:
                          coachColor = Colors.orange;
                          coachIcon = Icons.warning_amber_rounded;
                          break;
                        case CoachMood.celebration:
                          coachColor = BudgetMindColors.accent;
                          coachIcon = Icons.celebration;
                          break;
                        case CoachMood.optimistic:
                        default:
                          coachColor = BudgetMindColors.primary;
                          coachIcon = Icons.psychology;
                          break;
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: 20),
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              coachColor.withOpacity(0.18),
                              BudgetMindColors.surface.withOpacity(0.9),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: coachColor.withOpacity(0.4)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: coachColor.withOpacity(0.25),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(coachIcon, color: coachColor, size: 18),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      insight.title,
                                      style: TextStyle(
                                        color: coachColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    insight.shengTag,
                                    style: const TextStyle(fontSize: 10, color: Colors.white70, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              insight.message,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.white,
                                height: 1.4,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(Icons.lightbulb_outline, size: 14, color: BudgetMindColors.accent),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    insight.actionPrompt,
                                    style: const TextStyle(fontSize: 11, color: BudgetMindColors.accent, fontStyle: FontStyle.italic),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  // Make New Payment / Launch Kenyan Gateway Action Button
                  Container(
                    margin: const EdgeInsets.only(bottom: 20),
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E5B42),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 3,
                      ),
                      onPressed: () => MakePaymentBottomSheet.show(context),
                      icon: const Icon(Icons.send_to_mobile, size: 20),
                      label: const Text(
                        'Make Payment (M-Pesa • Equity • KCB • DTB)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ),

                  // Quick Actions Row
                  Row(
                    children: [
                      Expanded(
                        child: _buildQuickAction(
                          icon: Icons.account_balance_wallet,
                          label: 'Sources',
                          color: BudgetMindColors.primary,
                          onTap: () => Navigator.of(context).pushNamed('/accounts'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildQuickAction(
                          icon: Icons.receipt_long,
                          label: 'Transactions',
                          color: BudgetMindColors.info,
                          onTap: () => Navigator.of(context).pushNamed('/transactions'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildQuickAction(
                          icon: Icons.pie_chart,
                          label: 'Budgets',
                          color: BudgetMindColors.accent,
                          onTap: () => Navigator.of(context).pushNamed('/budgets'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildQuickAction(
                          icon: Icons.category,
                          label: 'Categories',
                          color: const Color(0xFF9C27B0),
                          onTap: () => Navigator.of(context).pushNamed('/categories'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Active Budget Card Section (Real-Time Reactive with Live Transactions)
                  Consumer2<BudgetProvider, TransactionProvider>(
                    builder: (context, budgetProvider, txProvider, _) {
                      final cycle = budgetProvider.currentCycle;
                      if (cycle == null) {
                        return _buildGlassCard(
                          onTap: () => Navigator.of(context).pushNamed('/setup-budget'),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: BudgetMindColors.primary.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.add_chart, color: BudgetMindColors.primary),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'No Active Budget',
                                        style: Theme.of(context).textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Tap to set up your monthly or payday budget',
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.chevron_right, color: BudgetMindColors.textMuted),
                              ],
                            ),
                          ),
                        );
                      }

                      final allTx = txProvider.transactions;
                      final cycleStart = cycle.startDate.subtract(const Duration(seconds: 1));
                      final cycleEnd = cycle.endDate.add(const Duration(days: 1));

                      // Real-time calculation of cycle expenses and income
                      final double liveCycleSpent = allTx
                          .where((t) =>
                              (t.type == 'expense' || t.type == 'loan_repayment') &&
                              t.transactionDate.isAfter(cycleStart) &&
                              t.transactionDate.isBefore(cycleEnd))
                          .fold(0.0, (sum, t) => sum + t.amount);

                      final double liveCycleIncome = allTx
                          .where((t) =>
                              (t.type == 'income' || t.type == 'loan_received') &&
                              t.transactionDate.isAfter(cycleStart) &&
                              t.transactionDate.isBefore(cycleEnd))
                          .fold(0.0, (sum, t) => sum + t.amount);

                      final double liveEffectiveBudget = cycle.budgetAmount + liveCycleIncome;
                      final double liveRemaining = liveEffectiveBudget - liveCycleSpent;
                      final isOverBudget = liveRemaining < 0;

                      final now = DateTime.now();
                      final int daysLeft = cycle.endDate.difference(now).inDays.clamp(1, 31);
                      final double liveDailyTarget = (liveRemaining > 0 ? (liveRemaining / daysLeft) : 0.0);

                      final double todaySpent = allTx
                          .where((t) =>
                              (t.type == 'expense' || t.type == 'loan_repayment') &&
                              t.transactionDate.year == now.year &&
                              t.transactionDate.month == now.month &&
                              t.transactionDate.day == now.day)
                          .fold(0.0, (sum, t) => sum + t.amount);

                      final double progress = liveEffectiveBudget > 0
                          ? (liveCycleSpent / liveEffectiveBudget).clamp(0.0, 1.0)
                          : 0.0;

                      return _buildGlassCard(
                        onTap: () => Navigator.of(context).pushNamed('/budgets'),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.pie_chart,
                                        size: 18,
                                        color: isOverBudget ? BudgetMindColors.danger : BudgetMindColors.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Active Budget Cycle',
                                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                              color: isOverBudget ? BudgetMindColors.danger : BudgetMindColors.primary,
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: BudgetMindColors.surface,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                                    ),
                                    child: Text(
                                      '$daysLeft days left',
                                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                            color: BudgetMindColors.textMuted,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Remaining to Spend',
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              color: BudgetMindColors.textMuted,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'KES ${liveRemaining.toStringAsFixed(2)}',
                                        style: BudgetMindTheme.dataStyle.copyWith(
                                          fontSize: 26,
                                          fontWeight: FontWeight.bold,
                                          color: isOverBudget ? BudgetMindColors.danger : BudgetMindColors.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Daily Target',
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              color: BudgetMindColors.textMuted,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'KES ${liveDailyTarget.toStringAsFixed(0)}/day',
                                        style: BudgetMindTheme.dataStyle.copyWith(
                                          fontSize: 16,
                                          color: BudgetMindColors.accent,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        'Spent today: KES ${todaySpent.toStringAsFixed(0)}',
                                        style: const TextStyle(fontSize: 10, color: BudgetMindColors.textMuted),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Today's spend vs today's allowance. This is the
                              // number people actually act on, so it gets its
                              // own row rather than being buried in the totals.
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: BudgetMindColors.bgDark.withOpacity(0.45),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: cycle.isOverDailyTarget
                                        ? BudgetMindColors.danger.withOpacity(0.35)
                                        : Colors.white.withOpacity(0.06),
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.today_outlined,
                                                  size: 13,
                                                  color: cycle.isOverDailyTarget
                                                      ? BudgetMindColors.danger
                                                      : BudgetMindColors.accent,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  "Today's Spend",
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        color: BudgetMindColors
                                                            .textMuted,
                                                      ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'KES ${cycle.dailySpend.toStringAsFixed(2)}',
                                              style: BudgetMindTheme.dataStyle
                                                  .copyWith(
                                                fontSize: 20,
                                                fontWeight: FontWeight.bold,
                                                color: cycle.isOverDailyTarget
                                                    ? BudgetMindColors.danger
                                                    : BudgetMindColors
                                                        .textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              cycle.isOverDailyTarget
                                                  ? 'Over by'
                                                  : 'Left today',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: BudgetMindColors
                                                        .textMuted,
                                                  ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              cycle.isOverDailyTarget
                                                  ? 'KES ${(cycle.dailySpend - cycle.dailyTarget).toStringAsFixed(0)}'
                                                  : 'KES ${cycle.remainingToday.toStringAsFixed(0)}',
                                              style: BudgetMindTheme.dataStyle
                                                  .copyWith(
                                                fontSize: 15,
                                                fontWeight: FontWeight.bold,
                                                color: cycle.isOverDailyTarget
                                                    ? BudgetMindColors.danger
                                                    : BudgetMindColors.primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    if (cycle.dailyTarget > 0) ...[
                                      const SizedBox(height: 10),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: cycle.dailyProgress,
                                          minHeight: 5,
                                          color: cycle.isOverDailyTarget
                                              ? BudgetMindColors.danger
                                              : BudgetMindColors.accent,
                                          backgroundColor: BudgetMindColors
                                              .textMuted
                                              .withOpacity(0.2),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Target KES ${cycle.dailyTarget.toStringAsFixed(0)}/day',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color: BudgetMindColors
                                                      .textMuted,
                                                ),
                                          ),
                                          if (cycle.weeklyAverage > 0)
                                            Text(
                                              '7-day avg KES ${cycle.weeklyAverage.toStringAsFixed(0)}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall
                                                  ?.copyWith(
                                                    color: BudgetMindColors
                                                        .textMuted,
                                                  ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),

                              const SizedBox(height: 16),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 8,
                                  color: isOverBudget ? BudgetMindColors.danger : BudgetMindColors.primary,
                                  backgroundColor: BudgetMindColors.textMuted.withOpacity(0.2),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Spent KES ${liveCycleSpent.toStringAsFixed(0)}',
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                          color: BudgetMindColors.textMuted,
                                        ),
                                  ),
                                  Text(
                                    'Available KES ${liveEffectiveBudget.toStringAsFixed(0)}',
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                          color: BudgetMindColors.textMuted,
                                        ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 28),

                  // Recent Transactions Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Recent Transactions',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pushNamed('/transactions'),
                        child: const Text('View All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Recent Transactions List
                  Consumer<TransactionProvider>(
                    builder: (context, transactionProvider, _) {
                      final recent = transactionProvider.getRecentTransactions(limit: 6);

                      if (transactionProvider.isLoading && recent.isEmpty) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }

                      if (recent.isEmpty) {
                        return Container(
                          padding: const EdgeInsets.all(24),
                          alignment: Alignment.center,
                          child: Text(
                            'No transactions recorded yet',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        );
                      }

                      return Column(
                        children: recent.map((tx) {
                          final typeColor = _getTransactionTypeColor(tx.type);
                          final typeIcon = _getTransactionTypeIcon(tx.type);
                          final isExpense = tx.type == 'expense' || tx.type == 'loan_repayment';

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: typeColor.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(typeIcon, color: typeColor, size: 20),
                              ),
                              title: Text(
                                tx.merchant ?? tx.description ?? tx.type.toUpperCase(),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              subtitle: Text(
                                '${DateFormat('MMM d').format(tx.transactionDate)} • ${tx.categoryName ?? tx.type}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              trailing: Text(
                                '${isExpense ? '-' : '+'}KES ${tx.amount.toStringAsFixed(2)}',
                                style: BudgetMindTheme.dataStyle.copyWith(
                                  fontSize: 14,
                                  color: typeColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).pushNamed('/add-transaction'),
        icon: const Icon(Icons.add),
        label: const Text('Add Transaction'),
      ),
    );
  }
}
