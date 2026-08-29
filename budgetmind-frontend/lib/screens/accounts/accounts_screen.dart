import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/account_provider.dart';
import '../../theme/theme.dart';
import 'add_edit_account_screen.dart';

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key});

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AccountProvider>().fetchSummary();
    });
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Funding Sources & Balances'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<AccountProvider>().fetchSummary(),
          ),
        ],
      ),
      body: Consumer<AccountProvider>(
        builder: (context, accountProvider, _) {
          if (accountProvider.isLoading && accountProvider.accounts.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          final accounts = accountProvider.accounts;
          final totalBalance = accountProvider.totalBalance;

          return RefreshIndicator(
            onRefresh: () => accountProvider.fetchSummary(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Total Balance Header Card
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF1E3329),
                        Color(0xFF14241D),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: BudgetMindColors.primary.withOpacity(0.3),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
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
                            'TOTAL AVAILABLE BALANCE',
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
                              '${accounts.length} Sources',
                              style: const TextStyle(
                                color: BudgetMindColors.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'KES ${totalBalance.toStringAsFixed(2)}',
                        style: BudgetMindTheme.dataStyle.copyWith(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Combined net funds across all linked M-Pesa, bank, cash, and SACCO sources',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: BudgetMindColors.textMuted,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Individual Funding Sources',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    Text(
                      'Star favorite',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: BudgetMindColors.textMuted,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (accounts.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(32),
                    alignment: Alignment.center,
                    child: Column(
                      children: [
                        Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 64,
                          color: BudgetMindColors.textMuted.withOpacity(0.5),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No funding sources added yet',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tap + to add your M-Pesa, Bank, or Cash wallet',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                else
                  ...accounts.map((account) {
                    final color = _getAccountColor(account.type);
                    final icon = _getAccountIcon(account.type);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AddEditAccountScreen(account: account),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: color.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(icon, color: color),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            account.name,
                                            style: Theme.of(context).textTheme.titleMedium,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (account.isFavorite) ...[
                                          const SizedBox(width: 6),
                                          const Icon(Icons.star, size: 16, color: Colors.amber),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      account.type.replaceAll('_', ' ').toUpperCase(),
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                            color: BudgetMindColors.textMuted,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'KES ${account.currentBalance.toStringAsFixed(2)}',
                                    style: BudgetMindTheme.dataStyle.copyWith(
                                      fontSize: 16,
                                      color: BudgetMindColors.textPrimary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Tap to adjust',
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                          color: BudgetMindColors.primary,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                icon: Icon(
                                  account.isFavorite ? Icons.star : Icons.star_border,
                                  color: account.isFavorite ? Colors.amber : BudgetMindColors.textMuted,
                                  size: 20,
                                ),
                                tooltip: account.isFavorite ? 'Remove Favorite' : 'Set as Favorite',
                                onPressed: () {
                                  accountProvider.toggleFavorite(account.id);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const AddEditAccountScreen(),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Add Source'),
      ),
    );
  }
}
