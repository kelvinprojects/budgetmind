import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/account_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../providers/category_provider.dart';
import '../../services/notification_parser_service.dart';
import '../../theme/theme.dart';

class RawMessageParserScreen extends StatefulWidget {
  final String? initialText;
  const RawMessageParserScreen({super.key, this.initialText});

  @override
  State<RawMessageParserScreen> createState() => _RawMessageParserScreenState();
}

class _RawMessageParserScreenState extends State<RawMessageParserScreen> {
  final _messageController = TextEditingController();
  ParsedTransactionSuggestion? _parsed;
  Account? _selectedAccount;
  Category? _selectedCategory;
  bool _reconcileBalance = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialText != null && widget.initialText!.isNotEmpty) {
      _messageController.text = widget.initialText!;
      _parseRaw(widget.initialText!);
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  void _parseRaw(String text) {
    if (text.trim().isEmpty) {
      setState(() {
        _parsed = null;
      });
      return;
    }
    final parsed = NotificationParserService().parseMessage(text);
    setState(() {
      _parsed = parsed;
    });

    // Auto-select M-Pesa account if available
    final accounts = context.read<AccountProvider>().accounts;
    if (accounts.isNotEmpty && _selectedAccount == null) {
      final mpesaAcc = accounts.firstWhere(
        (a) => a.type.toLowerCase() == 'mpesa',
        orElse: () => accounts.first,
      );
      setState(() {
        _selectedAccount = mpesaAcc;
      });
    }
  }

  Future<void> _handleSave() async {
    if (_parsed == null) return;
    if (_selectedAccount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a funding source account')),
      );
      return;
    }

    setState(() => _isSaving = true);
    final txProvider = context.read<TransactionProvider>();
    final accountProvider = context.read<AccountProvider>();

    try {
      final isExpense = _parsed!.type == 'expense' || _parsed!.type == 'loan_repayment';
      final isIncome = _parsed!.type == 'income' || _parsed!.type == 'loan_received';

      // 1. Record primary transaction
      await txProvider.createTransaction(
        type: _parsed!.type,
        amount: _parsed!.amount,
        fromAccountId: isExpense ? _selectedAccount!.id : null,
        toAccountId: isIncome ? _selectedAccount!.id : null,
        categoryId: _selectedCategory?.id,
        merchant: _parsed!.merchantOrSender,
        description: _parsed!.description,
        transactionDate: _parsed!.timestamp,
      );

      // 2. If transaction cost / fee was detected, record fee transaction
      if (_parsed!.fee > 0 && isExpense) {
        await txProvider.createTransaction(
          type: 'expense',
          amount: _parsed!.fee,
          fromAccountId: _selectedAccount!.id,
          categoryId: _selectedCategory?.id,
          merchant: 'M-Pesa / Bank Fee',
          description: 'Transaction fee for ${_parsed!.referenceCode}',
          transactionDate: _parsed!.timestamp,
        );
      }

      // 3. If carrier stated balance was detected and reconcile is checked, audit and align balance
      if (_reconcileBalance && _parsed!.carrierBalance != null) {
        await accountProvider.adjustBalance(
          accountId: _selectedAccount!.id,
          newBalance: _parsed!.carrierBalance!,
          reason: 'Audited from carrier statement (${_parsed!.referenceCode})',
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Transaction saved & account figures updated successfully!'),
            backgroundColor: BudgetMindColors.primary,
          ),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to record transaction: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountProvider = context.watch<AccountProvider>();
    final categoryProvider = context.watch<CategoryProvider>();
    final accounts = accountProvider.accounts;
    final categories = categoryProvider.categories;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Parse SMS & Audit Balance'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Paste Raw SMS / Bank Message',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Paste any M-Pesa, Airtel Money, or Bank alert SMS to extract amounts, fees, and audit your live balance.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: BudgetMindColors.textMuted),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _messageController,
              maxLines: 5,
              onChanged: _parseRaw,
              decoration: InputDecoration(
                hintText: 'e.g. RK45HY7890 Confirmed. You have received Ksh2,500.00 from JOHN DOE... New M-PESA balance is Ksh15,400.00.',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                filled: true,
                fillColor: BudgetMindColors.surface,
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _messageController.clear();
                    _parseRaw('');
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),

            if (_parsed == null && _messageController.text.trim().isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.amber.withOpacity(0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.amber),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Could not automatically detect standard format. Please verify message text or enter details manually.',
                        style: TextStyle(color: Colors.amber, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (_parsed != null) ...[
              // Parsed Breakdown Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF192C23), Color(0xFF13221B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: BudgetMindColors.primary.withOpacity(0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _parsed!.type == 'income'
                                ? BudgetMindColors.primary.withOpacity(0.2)
                                : BudgetMindColors.danger.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _parsed!.type.toUpperCase(),
                            style: TextStyle(
                              color: _parsed!.type == 'income'
                                  ? BudgetMindColors.primary
                                  : BudgetMindColors.danger,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        if (_parsed!.referenceCode.isNotEmpty)
                          Text(
                            'Ref: ${_parsed!.referenceCode}',
                            style: const TextStyle(color: BudgetMindColors.textMuted, fontSize: 12),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'KES ${_parsed!.amount.toStringAsFixed(2)}',
                      style: BudgetMindTheme.dataStyle.copyWith(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _parsed!.merchantOrSender,
                      style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    if (_parsed!.fee > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Transaction Fee / Cost: KES ${_parsed!.fee.toStringAsFixed(2)}',
                        style: const TextStyle(color: Colors.amber, fontSize: 12),
                      ),
                    ],

                    // Carrier Balance Audit Row
                    if (_parsed!.carrierBalance != null) ...[
                      const Divider(height: 24, color: Colors.white12),
                      Row(
                        children: [
                          const Icon(Icons.verified_outlined, size: 18, color: BudgetMindColors.accent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Stated Carrier Balance: KES ${_parsed!.carrierBalance!.toStringAsFixed(2)}',
                              style: const TextStyle(
                                color: BudgetMindColors.accent,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Target Funding Source Dropdown
              Text('Funding Source Account', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: BudgetMindColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withOpacity(0.08)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<Account>(
                    value: _selectedAccount,
                    isExpanded: true,
                    dropdownColor: BudgetMindColors.surface,
                    items: accounts.map((acc) {
                      return DropdownMenuItem<Account>(
                        value: acc,
                        child: Row(
                          children: [
                            Text(acc.name, style: const TextStyle(color: Colors.white)),
                            const Spacer(),
                            Text(
                              'KES ${acc.currentBalance.toStringAsFixed(0)}',
                              style: const TextStyle(color: BudgetMindColors.textMuted, fontSize: 12),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (acc) => setState(() => _selectedAccount = acc),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Category Selector
              Text('Category', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: BudgetMindColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withOpacity(0.08)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<Category>(
                    value: _selectedCategory,
                    hint: Text(_parsed!.suggestedCategory, style: const TextStyle(color: Colors.white70)),
                    isExpanded: true,
                    dropdownColor: BudgetMindColors.surface,
                    items: categories.map((cat) {
                      return DropdownMenuItem<Category>(
                        value: cat,
                        child: Text(cat.name, style: const TextStyle(color: Colors.white)),
                      );
                    }).toList(),
                    onChanged: (cat) => setState(() => _selectedCategory = cat),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Audit Balance Checkbox
              if (_parsed!.carrierBalance != null && _selectedAccount != null) ...[
                CheckboxListTile(
                  value: _reconcileBalance,
                  onChanged: (val) => setState(() => _reconcileBalance = val ?? true),
                  contentPadding: EdgeInsets.zero,
                  activeColor: BudgetMindColors.primary,
                  title: Text(
                    'Reconcile ${_selectedAccount!.name} balance to KES ${_parsed!.carrierBalance!.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Current App Balance: KES ${_selectedAccount!.currentBalance.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 11, color: BudgetMindColors.textMuted),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Save Action Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _handleSave,
                  icon: _isSaving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.check_circle_outline),
                  label: Text(_isSaving ? 'Processing...' : 'Apply Transaction & Audit Figures'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: BudgetMindColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
