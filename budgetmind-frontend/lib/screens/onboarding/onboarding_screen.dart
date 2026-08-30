import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/constants.dart';
import '../../providers/account_provider.dart';
import '../../providers/budget_provider.dart';
import '../../theme/theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _currentStep = 0;
  String? _selectedPaydayRule = 'monthly';

  final _accountNameController = TextEditingController(text: 'Personal M-Pesa');
  final _accountBalanceController = TextEditingController();
  final _budgetController = TextEditingController();
  String _selectedAccountType = AccountType.mpesa;
  bool _isFavorite = true;
  bool _isAddingAccount = false;
  bool _isSettingUpBudget = false;

  @override
  void dispose() {
    _accountNameController.dispose();
    _accountBalanceController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  void _quickFillAccount(String name, String type) {
    setState(() {
      _accountNameController.text = name;
      _selectedAccountType = type;
      _isFavorite = type == AccountType.mpesa;
    });
  }

  Future<void> _addAccount() async {
    final name = _accountNameController.text.trim();
    final balanceText = _accountBalanceController.text.trim();

    if (name.isEmpty || balanceText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an account name and starting balance')),
      );
      return;
    }

    final balance = double.tryParse(balanceText) ?? 0.0;

    setState(() => _isAddingAccount = true);
    final accountProvider = context.read<AccountProvider>();

    try {
      await accountProvider.createAccount(
        name: name,
        type: _selectedAccountType,
        startingBalance: balance,
        isFavorite: _isFavorite,
      );

      setState(() {
        _accountNameController.clear();
        _accountBalanceController.clear();
        _selectedAccountType = AccountType.bank;
        _isFavorite = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$name added successfully! Add more or proceed to Budget Setup.'),
            backgroundColor: BudgetMindColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add account: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isAddingAccount = false);
    }
  }

  Future<void> _setupBudget() async {
    if (_budgetController.text.trim().isEmpty || _selectedPaydayRule == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your monthly budget limit')),
      );
      return;
    }

    setState(() => _isSettingUpBudget = true);
    final now = DateTime.now();
    final endDate = DateTime(now.year, now.month + 1, now.day);

    final budgetProvider = context.read<BudgetProvider>();
    try {
      await budgetProvider.setupBudgetCycle(
        startDate: now,
        endDate: endDate,
        budgetAmount: double.parse(_budgetController.text.trim()),
        paydayRule: _selectedPaydayRule!,
      );

      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/home');
      }
    } catch (e) {
      if (mounted) {
        // If budget fails, proceed to home anyway since accounts are ready
        Navigator.of(context).pushReplacementNamed('/home');
      }
    } finally {
      if (mounted) setState(() => _isSettingUpBudget = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountProvider = context.watch<AccountProvider>();
    final accounts = accountProvider.accounts;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Setup Your BudgetMind'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_currentStep == 0) ...[
              Text(
                'Add Your Funding Sources',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Add your M-Pesa lines, bank accounts, and cash wallets with their current balances.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: BudgetMindColors.textMuted),
              ),
              const SizedBox(height: 20),

              // Quick fill suggestions
              Text('Quick Suggestions', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.phone_android, size: 16, color: Color(0xFF4CAF50)),
                      label: const Text('Personal M-Pesa'),
                      onPressed: () => _quickFillAccount('Personal M-Pesa', AccountType.mpesa),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      avatar: const Icon(Icons.store, size: 16, color: Colors.orange),
                      label: const Text('M-Pesa Till / Pochi'),
                      onPressed: () => _quickFillAccount('M-Pesa Till', AccountType.business),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      avatar: const Icon(Icons.account_balance, size: 16, color: Colors.blue),
                      label: const Text('KCB Bank'),
                      onPressed: () => _quickFillAccount('KCB Bank', AccountType.bank),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      avatar: const Icon(Icons.account_balance, size: 16, color: Colors.indigo),
                      label: const Text('Equity Bank'),
                      onPressed: () => _quickFillAccount('Equity Bank', AccountType.bank),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      avatar: const Icon(Icons.payments, size: 16, color: BudgetMindColors.accent),
                      label: const Text('Cash Wallet'),
                      onPressed: () => _quickFillAccount('Cash Wallet', AccountType.cash),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              TextField(
                controller: _accountNameController,
                decoration: const InputDecoration(
                  labelText: 'Funding Source Name',
                  hintText: 'e.g. Safaricom M-Pesa, KCB Salary',
                ),
              ),
              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                value: _selectedAccountType,
                decoration: const InputDecoration(labelText: 'Account Type'),
                items: [
                  AccountType.mpesa,
                  AccountType.bank,
                  AccountType.cash,
                  AccountType.savings,
                  AccountType.business,
                  AccountType.investment,
                ]
                    .map((type) => DropdownMenuItem(
                          value: type,
                          child: Text(AccountType.displayName(type)),
                        ))
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _selectedAccountType = value);
                },
              ),
              const SizedBox(height: 16),

              TextField(
                controller: _accountBalanceController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Current Starting Balance (KES)',
                  hintText: '0.00',
                ),
              ),
              const SizedBox(height: 12),

              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _isFavorite,
                activeColor: BudgetMindColors.primary,
                title: const Text('Mark as Favorite Source (Quick access)'),
                onChanged: (val) => setState(() => _isFavorite = val ?? false),
              ),
              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isAddingAccount ? null : _addAccount,
                  icon: _isAddingAccount
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.add),
                  label: Text(_isAddingAccount ? 'Saving...' : 'Add Funding Source'),
                ),
              ),
              const SizedBox(height: 24),

              if (accounts.isNotEmpty) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Your Added Sources (${accounts.length})',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Total: KES ${accountProvider.totalBalance.toStringAsFixed(0)}',
                      style: const TextStyle(color: BudgetMindColors.primary, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...accounts.map((acc) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Icon(
                          acc.type == 'mpesa'
                              ? Icons.phone_android
                              : (acc.type == 'bank' ? Icons.account_balance : Icons.payments),
                          color: BudgetMindColors.primary,
                        ),
                        title: Text(acc.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(AccountType.displayName(acc.type)),
                        trailing: Text(
                          'KES ${acc.currentBalance.toStringAsFixed(2)}',
                          style: BudgetMindTheme.dataStyle.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    )),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: BudgetMindColors.accent,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    onPressed: () => setState(() => _currentStep = 1),
                    child: const Text('Continue to Budget Setup →', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ],

            if (_currentStep == 1) ...[
              Text(
                'Step 2: Set Monthly Budget',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Set your overall spending target for this month. BudgetMind will compute your daily spendable target.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: BudgetMindColors.textMuted),
              ),
              const SizedBox(height: 24),

              TextField(
                controller: _budgetController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Monthly Target Budget (KES)',
                  hintText: 'e.g. 45000',
                  helperText: 'Total spendable budget for the cycle',
                ),
              ),
              const SizedBox(height: 24),

              Text('Payday Cycle', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              ...['Monthly (End of Month)', 'Biweekly', 'Weekly', 'Custom']
                  .map((rule) => RadioListTile<String>(
                        value: rule.split(' ')[0].toLowerCase(),
                        groupValue: _selectedPaydayRule,
                        activeColor: BudgetMindColors.primary,
                        title: Text(rule),
                        onChanged: (value) => setState(() => _selectedPaydayRule = value),
                      )),
              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: BudgetMindColors.primary,
                  ),
                  onPressed: _isSettingUpBudget ? null : _setupBudget,
                  child: Text(
                    _isSettingUpBudget ? 'Finalizing Setup...' : 'Complete Setup & Launch Dashboard',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => setState(() => _currentStep = 0),
                  child: const Text('Back to Funding Sources', style: TextStyle(color: BudgetMindColors.textMuted)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
