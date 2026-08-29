import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/account_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../services/notification_parser_service.dart';
import '../../theme/theme.dart';

class AddEditTransactionScreen extends StatefulWidget {
  final ParsedTransactionSuggestion? initialSuggestion;

  const AddEditTransactionScreen({
    super.key,
    this.initialSuggestion,
  });

  @override
  State<AddEditTransactionScreen> createState() => _AddEditTransactionScreenState();
}

class _AddEditTransactionScreenState extends State<AddEditTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  String _type = 'expense'; // expense, income, transfer
  final _amountController = TextEditingController();
  final _merchantController = TextEditingController();
  final _descriptionController = TextEditingController();
  String? _fromAccountId;
  String? _toAccountId;
  String? _categoryId;
  DateTime _transactionDate = DateTime.now();

  @override
  void initState() {
    super.initState();

    if (widget.initialSuggestion != null) {
      final s = widget.initialSuggestion!;
      _type = s.type;
      _amountController.text = s.amount > 0 ? s.amount.toStringAsFixed(2) : '';
      _merchantController.text = s.merchantOrSender;
      _descriptionController.text = 'Auto-detected (${s.referenceCode})';
      _transactionDate = s.timestamp;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final accountProvider = context.read<AccountProvider>();
      final categoryProvider = context.read<CategoryProvider>();

      if (accountProvider.accounts.isEmpty) {
        accountProvider.fetchAccounts();
      }
      if (categoryProvider.categories.isEmpty) {
        categoryProvider.fetchCategories();
      }

      if (accountProvider.accounts.isNotEmpty && _fromAccountId == null && _toAccountId == null) {
        final fav = accountProvider.favoriteAccounts;
        final defaultAccount = fav.isNotEmpty ? fav.first : accountProvider.accounts.first;
        setState(() {
          _fromAccountId = defaultAccount.id;
          if (accountProvider.accounts.length > 1) {
            _toAccountId = accountProvider.accounts.firstWhere(
              (a) => a.id != defaultAccount.id,
              orElse: () => accountProvider.accounts.last,
            ).id;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _transactionDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null && picked != _transactionDate) {
      setState(() => _transactionDate = picked);
    }
  }

  Future<void> _handleSubmit({bool confirmOverdraft = false}) async {
    if (!_formKey.currentState!.validate()) return;

    final parsedAmount = double.tryParse(_amountController.text.trim());
    if (parsedAmount == null || parsedAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid positive amount')),
      );
      return;
    }

    if (_type == 'expense' && _fromAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an account for this expense')),
      );
      return;
    }

    if (_type == 'income' && _toAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a destination account for income')),
      );
      return;
    }

    if (_type == 'transfer') {
      if (_fromAccountId == null || _toAccountId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select both source and destination accounts')),
        );
        return;
      }
      if (_fromAccountId == _toAccountId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Source and destination accounts must be different')),
        );
        return;
      }
    }

    final transactionProvider = context.read<TransactionProvider>();
    final accountProvider = context.read<AccountProvider>();

    final result = await transactionProvider.createTransaction(
      type: _type,
      amount: parsedAmount,
      fromAccountId: (_type == 'expense' || _type == 'transfer') ? _fromAccountId : null,
      toAccountId: (_type == 'income' || _type == 'transfer') ? _toAccountId : null,
      categoryId: _categoryId,
      merchant: _merchantController.text.trim().isNotEmpty ? _merchantController.text.trim() : null,
      description: _descriptionController.text.trim().isNotEmpty
          ? _descriptionController.text.trim()
          : null,
      transactionDate: _transactionDate,
      confirmOverdraft: confirmOverdraft,
    );

    if (!mounted) return;

    // Check for Overdraft 409 confirmation flow
    if (result['requiresConfirmation'] == true) {
      final overBy = result['overBy'] as double? ?? 0.0;
      final shouldProceed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: BudgetMindColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.amber),
              SizedBox(width: 8),
              Text('Budget Overdraft'),
            ],
          ),
          content: Text(
            'This transaction will put your current budget cycle over by KES ${overBy.toStringAsFixed(2)}.\n\nDo you want to continue?',
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel', style: TextStyle(color: BudgetMindColors.textMuted)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: BudgetMindColors.warning,
                foregroundColor: Colors.black,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Confirm Overdraft'),
            ),
          ],
        ),
      );

      if (shouldProceed == true) {
        await _handleSubmit(confirmOverdraft: true);
      }
      return;
    }

    if (result['success'] == true) {
      if (widget.initialSuggestion != null) {
        NotificationParserService().dismissSuggestion(widget.initialSuggestion!.id);
      }
      await accountProvider.fetchAccounts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Transaction recorded successfully'),
            backgroundColor: BudgetMindColors.primary,
          ),
        );
        Navigator.of(context).pop();
      }
    } else if (result['error'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['error']!)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountProvider = context.watch<AccountProvider>();
    final categoryProvider = context.watch<CategoryProvider>();
    final accounts = accountProvider.accounts;
    final favoriteAccounts = accountProvider.favoriteAccounts;
    final categories = categoryProvider.categories;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initialSuggestion != null ? 'Confirm Detected Transaction' : 'Add Transaction'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.initialSuggestion != null) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 20),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: BudgetMindColors.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BudgetMindColors.primary.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.notifications_active, color: BudgetMindColors.primary, size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Parsed from notification (${widget.initialSuggestion!.referenceCode}). Review details before saving.',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Type selector
                Row(
                  children: [
                    Expanded(child: _buildTypeButton('expense', 'Expense', Icons.arrow_upward)),
                    const SizedBox(width: 8),
                    Expanded(child: _buildTypeButton('income', 'Income', Icons.arrow_downward)),
                    const SizedBox(width: 8),
                    Expanded(child: _buildTypeButton('transfer', 'Transfer', Icons.swap_horiz)),
                  ],
                ),
                const SizedBox(height: 24),

                // Amount
                Text('Amount', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: BudgetMindTheme.dataStyle.copyWith(fontSize: 24),
                  decoration: InputDecoration(
                    prefixText: 'KES ',
                    prefixStyle: BudgetMindTheme.dataStyle.copyWith(
                      fontSize: 24,
                      color: BudgetMindColors.textMuted,
                    ),
                    hintText: '0.00',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Enter amount';
                    if (double.tryParse(v.trim()) == null) return 'Enter a valid number';
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                // Favorite Quick-Select Chips
                if (favoriteAccounts.isNotEmpty && _type != 'transfer') ...[
                  Row(
                    children: [
                      const Icon(Icons.star, color: Colors.amber, size: 16),
                      const SizedBox(width: 6),
                      Text('Favorite Funding Sources', style: Theme.of(context).textTheme.titleSmall),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: favoriteAccounts.map((fav) {
                      final isSelected = (_type == 'expense' && _fromAccountId == fav.id) ||
                          (_type == 'income' && _toAccountId == fav.id);
                      return ChoiceChip(
                        label: Text('${fav.name} (KES ${fav.currentBalance.toStringAsFixed(0)})'),
                        selected: isSelected,
                        selectedColor: BudgetMindColors.primary.withOpacity(0.3),
                        backgroundColor: BudgetMindColors.surface,
                        labelStyle: TextStyle(
                          color: isSelected ? BudgetMindColors.primary : BudgetMindColors.textMuted,
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                        avatar: Icon(
                          Icons.check_circle,
                          size: 16,
                          color: isSelected ? BudgetMindColors.primary : Colors.transparent,
                        ),
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              if (_type == 'expense') {
                                _fromAccountId = fav.id;
                              } else {
                                _toAccountId = fav.id;
                              }
                            });
                          }
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                ],

                // Account Selection
                if (_type == 'expense' || _type == 'transfer') ...[
                  Text('From Account', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: accounts.any((a) => a.id == _fromAccountId) ? _fromAccountId : null,
                    dropdownColor: BudgetMindColors.surface,
                    decoration: const InputDecoration(),
                    hint: const Text('Select Source Account'),
                    items: accounts.map((account) {
                      return DropdownMenuItem<String>(
                        value: account.id,
                        child: Row(
                          children: [
                            if (account.isFavorite) ...[
                              const Icon(Icons.star, size: 14, color: Colors.amber),
                              const SizedBox(width: 6),
                            ],
                            Text('${account.name} (KES ${account.currentBalance.toStringAsFixed(0)})'),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _fromAccountId = val),
                  ),
                  const SizedBox(height: 20),
                ],

                if (_type == 'income' || _type == 'transfer') ...[
                  Text('To Account', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: accounts.any((a) => a.id == _toAccountId) ? _toAccountId : null,
                    dropdownColor: BudgetMindColors.surface,
                    decoration: const InputDecoration(),
                    hint: const Text('Select Destination Account'),
                    items: accounts.map((account) {
                      return DropdownMenuItem<String>(
                        value: account.id,
                        child: Row(
                          children: [
                            if (account.isFavorite) ...[
                              const Icon(Icons.star, size: 14, color: Colors.amber),
                              const SizedBox(width: 6),
                            ],
                            Text('${account.name} (KES ${account.currentBalance.toStringAsFixed(0)})'),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _toAccountId = val),
                  ),
                  const SizedBox(height: 20),
                ],

                // Category Selection (Expense / Income)
                if (_type != 'transfer') ...[
                  Text('Category', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: categories.any((c) => c.id == _categoryId) ? _categoryId : null,
                    dropdownColor: BudgetMindColors.surface,
                    decoration: const InputDecoration(),
                    hint: const Text('Select Category (Optional)'),
                    items: categories.map((cat) {
                      return DropdownMenuItem<String>(
                        value: cat.id,
                        child: Text(cat.name),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _categoryId = val),
                  ),
                  const SizedBox(height: 20),
                ],

                // Merchant / Payee
                Text(
                  _type == 'expense' ? 'Merchant / Payee' : 'Source / Payer',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _merchantController,
                  decoration: InputDecoration(
                    hintText: _type == 'expense'
                        ? 'e.g. Naivas Supermarket, Quickmart, KPLC'
                        : 'e.g. Salary, Client payment, Friend',
                  ),
                ),
                const SizedBox(height: 20),

                // Description
                Text('Description / Notes', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Monthly grocery restock',
                  ),
                ),
                const SizedBox(height: 20),

                // Date
                Text('Transaction Date', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _selectDate,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: BudgetMindColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BudgetMindColors.textMuted, width: 0.5),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          DateFormat('EEEE, MMM d, yyyy').format(_transactionDate),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const Icon(Icons.calendar_today, size: 18, color: BudgetMindColors.primary),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 32),

                // Submit Button
                Consumer<TransactionProvider>(
                  builder: (context, provider, _) {
                    return SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: provider.isLoading ? null : () => _handleSubmit(confirmOverdraft: false),
                        child: provider.isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(widget.initialSuggestion != null ? 'Confirm & Save' : 'Save Transaction'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTypeButton(String value, String label, IconData icon) {
    final isSelected = _type == value;
    Color activeColor;
    if (value == 'expense') {
      activeColor = BudgetMindColors.danger;
    } else if (value == 'income') {
      activeColor = BudgetMindColors.primary;
    } else {
      activeColor = BudgetMindColors.info;
    }

    return InkWell(
      onTap: () => setState(() => _type = value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withOpacity(0.2) : BudgetMindColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? activeColor : Colors.white.withOpacity(0.08),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: isSelected ? activeColor : BudgetMindColors.textMuted, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : BudgetMindColors.textMuted,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
