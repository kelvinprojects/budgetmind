import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/account_provider.dart';
import '../../theme/theme.dart';

class AddEditAccountScreen extends StatefulWidget {
  final Account? account;

  const AddEditAccountScreen({super.key, this.account});

  @override
  State<AddEditAccountScreen> createState() => _AddEditAccountScreenState();
}

class _AddEditAccountScreenState extends State<AddEditAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _balanceController = TextEditingController();
  final _reasonController = TextEditingController(text: 'Manual balance adjustment');
  String _selectedType = 'mpesa';
  bool _isFavorite = false;
  bool _isEditing = false;

  final List<Map<String, dynamic>> _accountTypes = [
    {'value': 'mpesa', 'label': 'M-Pesa Line / Till', 'icon': Icons.phone_android},
    {'value': 'bank', 'label': 'Bank Account', 'icon': Icons.account_balance},
    {'value': 'cash', 'label': 'Cash Wallet', 'icon': Icons.payments},
    {'value': 'savings', 'label': 'Savings / SACCO', 'icon': Icons.savings},
    {'value': 'investment', 'label': 'Investment / Money Market', 'icon': Icons.trending_up},
    {'value': 'business', 'label': 'Business Account', 'icon': Icons.store},
    {'value': 'other', 'label': 'Other Account', 'icon': Icons.account_balance_wallet},
  ];

  @override
  void initState() {
    super.initState();
    if (widget.account != null) {
      _isEditing = true;
      _nameController.text = widget.account!.name;
      _selectedType = widget.account!.type;
      _isFavorite = widget.account!.isFavorite;
      _balanceController.text = widget.account!.currentBalance.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    final accountProvider = context.read<AccountProvider>();
    final parsedBalance = double.tryParse(_balanceController.text.trim()) ?? 0.0;

    if (_isEditing && widget.account != null) {
      // Adjust balance
      await accountProvider.adjustBalance(
        accountId: widget.account!.id,
        newBalance: parsedBalance,
        reason: _reasonController.text.trim(),
      );
    } else {
      // Create new funding source
      await accountProvider.createAccount(
        name: _nameController.text.trim(),
        type: _selectedType,
        startingBalance: parsedBalance,
        isFavorite: _isFavorite,
      );
    }

    if (mounted) {
      if (accountProvider.error == null) {
        Navigator.of(context).pop();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(accountProvider.error!)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Adjust Funding Source' : 'Add Funding Source'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!_isEditing) ...[
                  Text(
                    'Account / Source Name',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      hintText: 'e.g. Personal M-Pesa, Business Till, KCB Salary',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Please enter account name' : null,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Account Type',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _selectedType,
                    dropdownColor: BudgetMindColors.surface,
                    decoration: const InputDecoration(),
                    items: _accountTypes.map((type) {
                      return DropdownMenuItem<String>(
                        value: type['value'] as String,
                        child: Row(
                          children: [
                            Icon(type['icon'] as IconData, size: 20, color: BudgetMindColors.primary),
                            const SizedBox(width: 12),
                            Text(type['label'] as String),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedType = val);
                    },
                  ),
                  const SizedBox(height: 20),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: BudgetMindColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: BudgetMindColors.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.account!.name,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                'Current: KES ${widget.account!.currentBalance.toStringAsFixed(2)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                Text(
                  _isEditing ? 'New Balance (KES)' : 'Starting Balance (KES)',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _balanceController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    prefixText: 'KES ',
                    hintText: '0.00',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Please enter amount';
                    if (double.tryParse(v.trim()) == null) return 'Enter a valid number';
                    return null;
                  },
                ),
                if (!_isEditing) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: BudgetMindColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Mark as Favorite Source', style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text(
                        'Pops up first in quick-select chips during transactions',
                        style: TextStyle(fontSize: 12, color: BudgetMindColors.textMuted),
                      ),
                      value: _isFavorite,
                      activeColor: BudgetMindColors.primary,
                      onChanged: (val) => setState(() => _isFavorite = val),
                    ),
                  ),
                ],
                if (_isEditing) ...[
                  const SizedBox(height: 20),
                  Text(
                    'Adjustment Reason',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _reasonController,
                    decoration: const InputDecoration(
                      hintText: 'e.g. Statement reconciliation, Petty cash balance check',
                    ),
                  ),
                ],
                const SizedBox(height: 32),
                Consumer<AccountProvider>(
                  builder: (context, provider, _) {
                    return SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: provider.isLoading ? null : _handleSubmit,
                        child: provider.isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(_isEditing ? 'Update Balance' : 'Create Funding Source'),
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
}
