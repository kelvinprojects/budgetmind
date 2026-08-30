import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/transaction_provider.dart';
import '../../theme/theme.dart';
import 'add_edit_transaction_screen.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  String _selectedFilter = 'all'; // all, expense, income, transfer

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TransactionProvider>().fetchTransactions();
    });
  }

  Color _getTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'income':
      case 'loan_received':
        return BudgetMindColors.primary;
      case 'expense':
      case 'loan_repayment':
        return BudgetMindColors.danger;
      case 'transfer':
        return BudgetMindColors.info;
      default:
        return BudgetMindColors.textPrimary;
    }
  }

  IconData _getTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'income':
        return Icons.arrow_downward;
      case 'expense':
        return Icons.arrow_upward;
      case 'transfer':
        return Icons.swap_horiz;
      default:
        return Icons.receipt_long;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sms_outlined),
            tooltip: 'Parse SMS / Audit',
            onPressed: () => Navigator.of(context).pushNamed('/parse-message'),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<TransactionProvider>().fetchTransactions(),
          ),
        ],
      ),
      body: Consumer<TransactionProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && provider.transactions.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          final allTransactions = provider.transactions;
          final filteredTransactions = _selectedFilter == 'all'
              ? allTransactions
              : allTransactions.where((t) => t.type == _selectedFilter).toList();

          return RefreshIndicator(
            onRefresh: () => provider.fetchTransactions(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Filter chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('all', 'All'),
                      const SizedBox(width: 8),
                      _buildFilterChip('expense', 'Expenses'),
                      const SizedBox(width: 8),
                      _buildFilterChip('income', 'Income'),
                      const SizedBox(width: 8),
                      _buildFilterChip('transfer', 'Transfers'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Metrics summary
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: BudgetMindColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total In',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: BudgetMindColors.textMuted,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'KES ${provider.totalIncome.toStringAsFixed(0)}',
                              style: BudgetMindTheme.dataStyle.copyWith(
                                fontSize: 16,
                                color: BudgetMindColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 36,
                        color: Colors.white.withOpacity(0.1),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total Out',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: BudgetMindColors.textMuted,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'KES ${provider.totalExpenses.toStringAsFixed(0)}',
                              style: BudgetMindTheme.dataStyle.copyWith(
                                fontSize: 16,
                                color: BudgetMindColors.danger,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                if (filteredTransactions.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(40),
                    alignment: Alignment.center,
                    child: Column(
                      children: [
                        Icon(
                          Icons.receipt_outlined,
                          size: 64,
                          color: BudgetMindColors.textMuted.withOpacity(0.5),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No transactions found',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tap + to record your first transaction',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                else
                  ...filteredTransactions.map((tx) {
                    final color = _getTypeColor(tx.type);
                    final icon = _getTypeIcon(tx.type);
                    final isExpense = tx.type == 'expense';
                    final isIncome = tx.type == 'income';
                    final prefix = isIncome ? '+' : (isExpense ? '-' : '');

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(icon, color: color, size: 22),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tx.merchant?.isNotEmpty == true
                                        ? tx.merchant!
                                        : (tx.description?.isNotEmpty == true
                                            ? tx.description!
                                            : tx.type.toUpperCase()),
                                    style: Theme.of(context).textTheme.titleMedium,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      if (tx.categoryName != null) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: BudgetMindColors.primary.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            tx.categoryName!,
                                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                                  color: BudgetMindColors.primary,
                                                  fontSize: 10,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      Text(
                                        DateFormat('MMM d, yyyy').format(tx.transactionDate),
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              color: BudgetMindColors.textMuted,
                                              fontSize: 11,
                                            ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '$prefix KES ${tx.amount.toStringAsFixed(2)}',
                                  style: BudgetMindTheme.dataStyle.copyWith(
                                    fontSize: 15,
                                    color: color,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: tx.isConfirmed
                                        ? BudgetMindColors.primary.withOpacity(0.2)
                                        : BudgetMindColors.info.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    tx.status.toUpperCase(),
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                          color: tx.isConfirmed
                                              ? BudgetMindColors.primary
                                              : BudgetMindColors.info,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const AddEditTransactionScreen(),
            ),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _selectedFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: BudgetMindColors.primary,
      backgroundColor: BudgetMindColors.surface,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : BudgetMindColors.textMuted,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      onSelected: (selected) {
        if (selected) setState(() => _selectedFilter = value);
      },
    );
  }
}
