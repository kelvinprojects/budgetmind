import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/constants.dart';
import '../../models/models.dart';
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
  final List<Account> _accounts = [];
  String? _selectedPaydayRule;

  final _accountNameController = TextEditingController();
  final _accountBalanceController = TextEditingController();
  final _budgetController = TextEditingController();
  String? _selectedAccountType;

  @override
  void dispose() {
    _accountNameController.dispose();
    _accountBalanceController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _addAccount() async {
    if (_accountNameController.text.isEmpty ||
        _selectedAccountType == null ||
        _accountBalanceController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields')),
      );
      return;
    }

    final accountProvider = context.read<AccountProvider>();
    await accountProvider.createAccount(
      name: _accountNameController.text,
      type: _selectedAccountType!,
      startingBalance: double.parse(_accountBalanceController.text),
    );

    setState(() {
      _accounts.addAll(accountProvider.accounts);
      _accountNameController.clear();
      _accountBalanceController.clear();
      _selectedAccountType = null;
    });
  }

  Future<void> _setupBudget() async {
    if (_budgetController.text.isEmpty || _selectedPaydayRule == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields')),
      );
      return;
    }

    final now = DateTime.now();
    final endDate = DateTime(now.year, now.month + 1, now.day);

    final budgetProvider = context.read<BudgetProvider>();
    await budgetProvider.setupBudgetCycle(
      startDate: now,
      endDate: endDate,
      budgetAmount: double.parse(_budgetController.text),
      paydayRule: _selectedPaydayRule!,
    );

    if (mounted && budgetProvider.currentCycle != null) {
      Navigator.of(context).pushReplacementNamed('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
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
            // Step 1: Add Accounts
            if (_currentStep == 0) ...[
              Text(
                'Step 1: Add Your Accounts',
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Link your M-Pesa, bank accounts, and cash wallets with their current balances',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: BudgetMindColors.textMuted,
                ),
              ),
              const SizedBox(height: 32),
              TextField(
                controller: _accountNameController,
                decoration: const InputDecoration(labelText: 'Account Name'),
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
                ]
                    .map((type) => DropdownMenuItem(
                  value: type,
                  child: Text(AccountType.displayName(type)),
                ))
                    .toList(),
                onChanged: (value) => setState(() => _selectedAccountType = value),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _accountBalanceController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Current Balance (KES)'),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _addAccount,
                  child: const Text('Add Account'),
                ),
              ),
              const SizedBox(height: 32),
              if (_accounts.isNotEmpty) ...[
                Text(
                  'Your Accounts',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                ..._accounts.map((account) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AccountType.displayName(account.type),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            Text(
                              'KES ${account.currentBalance.toStringAsFixed(2)}',
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                color: BudgetMindColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => setState(() => _currentStep = 1),
                    child: const Text('Continue to Budget Setup'),
                  ),
                ),
              ],
            ],
            // Step 2: Budget Setup
            if (_currentStep == 1) ...[
              Text(
                'Step 2: Set Your Monthly Budget',
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Set your spending budget and payday schedule',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: BudgetMindColors.textMuted,
                ),
              ),
              const SizedBox(height: 32),
              TextField(
                controller: _budgetController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Monthly Budget (KES)',
                  helperText: 'Total amount you plan to spend this month',
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Payday Schedule',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              ...['Monthly', 'Biweekly', 'Weekly', 'Custom']
                  .map((rule) => RadioListTile<String>(
                value: rule.toLowerCase(),
                groupValue: _selectedPaydayRule,
                title: Text(rule),
                onChanged: (value) => setState(() => _selectedPaydayRule = value),
              )),
              const SizedBox(height: 48),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _setupBudget,
                  child: const Text('Complete Setup'),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => setState(() => _currentStep = 0),
                  child: const Text('Back'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
