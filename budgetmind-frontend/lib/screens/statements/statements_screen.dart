import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/account_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../services/auth_service.dart';
import '../../services/pdf_statement_service.dart';
import '../../theme/theme.dart';

class StatementsScreen extends StatefulWidget {
  const StatementsScreen({super.key});

  @override
  State<StatementsScreen> createState() => _StatementsScreenState();
}

class _StatementsScreenState extends State<StatementsScreen> {
  DateTime _startDate = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _endDate = DateTime.now();
  String _selectedPeriodLabel = 'This Month';
  Account? _filterAccount;
  bool _isExporting = false;

  void _setPeriod(String label, DateTime start, DateTime end) {
    setState(() {
      _selectedPeriodLabel = label;
      _startDate = start;
      _endDate = end;
    });
  }

  Future<void> _selectCustomDateRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: BudgetMindColors.primary,
              onPrimary: Colors.white,
              surface: BudgetMindColors.surface,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (range != null) {
      _setPeriod('Custom Range', range.start, range.end);
    }
  }

  Future<void> _handleExportPdf() async {
    setState(() => _isExporting = true);
    final txProvider = context.read<TransactionProvider>();
    final accProvider = context.read<AccountProvider>();
    final authService = context.read<AuthService>();

    final userEmail = authService.currentUser?.email ?? 'user@budgetmind.app';
    final userName = authService.currentUser?.displayName ?? userEmail.split('@')[0];

    try {
      await PdfStatementService.exportAndShareStatement(
        userName: userName,
        userEmail: userEmail,
        startDate: _startDate,
        endDate: _endDate,
        transactions: txProvider.transactions,
        accounts: accProvider.accounts,
        totalBalance: accProvider.totalBalance,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export PDF statement: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final txProvider = context.watch<TransactionProvider>();
    final accProvider = context.watch<AccountProvider>();

    final allTx = txProvider.transactions;
    final filtered = allTx.where((t) {
      final matchesDate = t.transactionDate.isAfter(_startDate.subtract(const Duration(seconds: 1))) &&
          t.transactionDate.isBefore(_endDate.add(const Duration(days: 1)));
      final matchesAccount = _filterAccount == null ||
          t.fromAccountId == _filterAccount!.id ||
          t.toAccountId == _filterAccount!.id;
      return matchesDate && matchesAccount;
    }).toList();

    final totalInflow = filtered
        .where((t) => t.type == 'income' || t.type == 'loan_received')
        .fold(0.0, (sum, t) => sum + t.amount);

    final totalOutflow = filtered
        .where((t) => t.type == 'expense' || t.type == 'loan_repayment')
        .fold(0.0, (sum, t) => sum + t.amount);

    final netCashflow = totalInflow - totalOutflow;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Financial Statements & Audits'),
        actions: [
          IconButton(
            icon: _isExporting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.picture_as_pdf, color: BudgetMindColors.primary),
            tooltip: 'Export as PDF',
            onPressed: _isExporting ? null : _handleExportPdf,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Period Selection Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildPeriodChip('This Month', () {
                  final now = DateTime.now();
                  _setPeriod('This Month', DateTime(now.year, now.month, 1), now);
                }),
                const SizedBox(width: 8),
                _buildPeriodChip('Last Month', () {
                  final now = DateTime.now();
                  final prevMonth = DateTime(now.year, now.month - 1, 1);
                  final lastDayOfPrev = DateTime(now.year, now.month, 0);
                  _setPeriod('Last Month', prevMonth, lastDayOfPrev);
                }),
                const SizedBox(width: 8),
                _buildPeriodChip('Last 90 Days', () {
                  final now = DateTime.now();
                  _setPeriod('Last 90 Days', now.subtract(const Duration(days: 90)), now);
                }),
                const SizedBox(width: 8),
                _buildPeriodChip('Custom Range', _selectCustomDateRange),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Source Account Filter Dropdown
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: BudgetMindColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withOpacity(0.06)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<Account?>(
                value: _filterAccount,
                hint: const Text('All Funding Sources', style: TextStyle(fontSize: 13, color: Colors.white70)),
                isExpanded: true,
                dropdownColor: BudgetMindColors.surface,
                items: [
                  const DropdownMenuItem<Account?>(
                    value: null,
                    child: Text('All Funding Sources (Combined)', style: TextStyle(fontSize: 13, color: Colors.white)),
                  ),
                  ...accProvider.accounts.map((acc) {
                    return DropdownMenuItem<Account?>(
                      value: acc,
                      child: Row(
                        children: [
                          Text(acc.name, style: const TextStyle(fontSize: 13, color: Colors.white)),
                          const Spacer(),
                          Text(
                            'KES ${acc.currentBalance.toStringAsFixed(0)}',
                            style: const TextStyle(color: BudgetMindColors.primary, fontSize: 12),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
                onChanged: (acc) => setState(() => _filterAccount = acc),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Date Range Label & PDF Export Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1B2E24), Color(0xFF14241C)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: BudgetMindColors.primary.withOpacity(0.35)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedPeriodLabel.toUpperCase(),
                      style: const TextStyle(
                        color: BudgetMindColors.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${DateFormat('MMM d, yyyy').format(_startDate)} - ${DateFormat('MMM d, yyyy').format(_endDate)}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: _isExporting ? null : _handleExportPdf,
                  icon: const Icon(Icons.download, size: 16),
                  label: const Text('Export PDF', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BudgetMindColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Summary Metrics Grid
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  'Total Inflow',
                  '+KES ${totalInflow.toStringAsFixed(0)}',
                  BudgetMindColors.primary,
                  Icons.arrow_downward,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricTile(
                  'Total Outflow',
                  '-KES ${totalOutflow.toStringAsFixed(0)}',
                  BudgetMindColors.danger,
                  Icons.arrow_upward,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  'Net Cashflow',
                  '${netCashflow >= 0 ? "+" : ""}KES ${netCashflow.toStringAsFixed(0)}',
                  netCashflow >= 0 ? BudgetMindColors.primary : BudgetMindColors.danger,
                  Icons.account_balance_wallet,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricTile(
                  'Transactions',
                  '${filtered.length} entries',
                  BudgetMindColors.info,
                  Icons.receipt_long,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Detailed Ledger Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Statement Ledger',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                '${filtered.length} items',
                style: const TextStyle(color: BudgetMindColors.textMuted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: BudgetMindColors.surface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text(
                'No transactions recorded in this statement period.',
                style: TextStyle(color: BudgetMindColors.textMuted),
              ),
            )
          else
            ...filtered.map((tx) {
              final isExpense = tx.type == 'expense' || tx.type == 'loan_repayment';
              final color = isExpense ? BudgetMindColors.danger : BudgetMindColors.primary;

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    tx.merchant ?? tx.description ?? tx.type.toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: Text(
                    '${DateFormat('MMM d, yyyy').format(tx.transactionDate)} • ${tx.categoryName ?? tx.type}',
                    style: const TextStyle(fontSize: 11, color: BudgetMindColors.textMuted),
                  ),
                  trailing: Text(
                    '${isExpense ? "-" : "+"}KES ${tx.amount.toStringAsFixed(2)}',
                    style: BudgetMindTheme.dataStyle.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildPeriodChip(String label, VoidCallback onTap) {
    final isSelected = _selectedPeriodLabel == label;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onTap(),
      selectedColor: BudgetMindColors.primary.withOpacity(0.25),
      labelStyle: TextStyle(
        color: isSelected ? BudgetMindColors.primary : Colors.white70,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        fontSize: 12,
      ),
      backgroundColor: BudgetMindColors.surface,
    );
  }

  Widget _buildMetricTile(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BudgetMindColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(fontSize: 11, color: BudgetMindColors.textMuted)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: BudgetMindTheme.dataStyle.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
