import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/budget_provider.dart';
import '../../theme/theme.dart';
import 'add_edit_budget_screen.dart';

class BudgetsScreen extends StatefulWidget {
  const BudgetsScreen({super.key});

  @override
  State<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends State<BudgetsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    final provider = context.read<BudgetProvider>();
    await provider.fetchCurrentCycle();
    if (provider.currentCycle != null) {
      await provider.fetchCycleAnalytics(provider.currentCycle!.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Budget Cycles & Targets'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
          ),
        ],
      ),
      body: Consumer<BudgetProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && provider.currentCycle == null) {
            return const Center(child: CircularProgressIndicator());
          }

          final cycle = provider.currentCycle;

          return RefreshIndicator(
            onRefresh: _loadData,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (cycle == null)
                  Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: BudgetMindColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.pie_chart_outline,
                          size: 64,
                          color: BudgetMindColors.textMuted.withOpacity(0.5),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No Active Budget Cycle',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Set up a salary or custom monthly budget cycle to track your spending targets and daily burn rate.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const AddEditBudgetScreen(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.add),
                          label: const Text('Setup Budget Cycle'),
                        ),
                      ],
                    ),
                  )
                else ...[
                  // Active Budget Card
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF1B2E24),
                          Color(0xFF13221A),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: BudgetMindColors.primary.withOpacity(0.3)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.25),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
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
                              'ACTIVE CYCLE',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: BudgetMindColors.primary,
                                    letterSpacing: 1.2,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: BudgetMindColors.primary.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${DateFormat('MMM d').format(cycle.startDate)} - ${DateFormat('MMM d').format(cycle.endDate)}',
                                style: const TextStyle(
                                  color: BudgetMindColors.primary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Remaining to Spend',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: BudgetMindColors.textMuted,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'KES ${cycle.remaining.toStringAsFixed(2)}',
                          style: BudgetMindTheme.dataStyle.copyWith(
                            fontSize: 34,
                            fontWeight: FontWeight.bold,
                            color: cycle.remaining >= 0
                                ? BudgetMindColors.primary
                                : BudgetMindColors.danger,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Breakdown sub-row
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Base Budget', style: TextStyle(fontSize: 10, color: BudgetMindColors.textMuted)),
                                  Text('KES ${cycle.budgetAmount.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                ],
                              ),
                              if (cycle.totalIncome > 0) ...[
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Income Added', style: TextStyle(fontSize: 10, color: BudgetMindColors.primary)),
                                    Text('+ KES ${cycle.totalIncome.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12, color: BudgetMindColors.primary, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ],
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Text('Total Spent', style: TextStyle(fontSize: 10, color: BudgetMindColors.danger)),
                                  Text('KES ${cycle.totalSpent.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12, color: BudgetMindColors.danger, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),
                        // Progress bar
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: cycle.effectiveBudget > 0
                                ? (cycle.totalSpent / cycle.effectiveBudget).clamp(0.0, 1.0)
                                : 0.0,
                            minHeight: 10,
                            color: cycle.totalSpent > cycle.effectiveBudget
                                ? BudgetMindColors.danger
                                : BudgetMindColors.primary,
                            backgroundColor: BudgetMindColors.textMuted.withOpacity(0.2),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: _buildMetricTile(
                                context,
                                'Daily Target',
                                'KES ${cycle.dailyTarget.toStringAsFixed(0)}/day',
                                BudgetMindColors.accent,
                              ),
                            ),
                            const SizedBox(width: 12),
                              Expanded(
                                child: _buildMetricTile(
                                  context,
                                  'Days Left',
                                  '${cycle.daysLeft} days',
                                  BudgetMindColors.info,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: BudgetMindColors.primary.withOpacity(0.5)),
                                foregroundColor: BudgetMindColors.primary,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const AddEditBudgetScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.tune, size: 16),
                              label: const Text('Adjust Dates or Start New Cycle (30 Days)'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),

                  // Analytics / Spending breakdown
                  Text(
                    'Category Analytics for Cycle',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),

                  if (provider.cycleAnalytics != null &&
                      provider.cycleAnalytics!['byCategory'] != null &&
                      (provider.cycleAnalytics!['byCategory'] as List).isNotEmpty) ...[
                    ...((provider.cycleAnalytics!['byCategory'] as List).map((cat) {
                      final name = cat['category_name'] ?? cat['categoryName'] ?? 'Uncategorized';
                      final total = (cat['total'] ?? 0).toDouble();
                      final percentage = cycle.totalSpent > 0
                          ? ((total / cycle.totalSpent) * 100).toStringAsFixed(1)
                          : '0';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(name, style: Theme.of(context).textTheme.titleSmall),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'KES ${total.toStringAsFixed(2)}',
                                    style: BudgetMindTheme.dataStyle.copyWith(
                                      fontSize: 14,
                                      color: BudgetMindColors.textPrimary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '$percentage% of spend',
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: BudgetMindColors.textMuted,
                                          fontSize: 10,
                                        ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }))
                  ] else
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: BudgetMindColors.surface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        'Record categorized expenses during this cycle to see category breakdown analytics here.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const AddEditBudgetScreen(),
            ),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildMetricTile(BuildContext context, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BudgetMindColors.surface.withOpacity(0.8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            value,
            style: BudgetMindTheme.dataStyle.copyWith(
              fontSize: 15,
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
