import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/account_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../providers/category_provider.dart';
import '../../services/notification_parser_service.dart';
import '../../theme/theme.dart';

/// Holds a parsed suggestion plus the per-row choices the user makes about it.
class _ImportItem {
  final ParsedTransactionSuggestion parsed;
  bool selected;
  Category? category;

  _ImportItem({required this.parsed, this.selected = true, this.category});
}

/// Paste one message or fifty. Each is parsed, listed with its own
/// accept/reject toggle, and imported oldest-first so balances land in the
/// order they actually happened.
class RawMessageParserScreen extends StatefulWidget {
  final String? initialText;
  const RawMessageParserScreen({super.key, this.initialText});

  @override
  State<RawMessageParserScreen> createState() => _RawMessageParserScreenState();
}

class _RawMessageParserScreenState extends State<RawMessageParserScreen> {
  final _messageController = TextEditingController();
  final _dateFmt = DateFormat('d MMM yyyy, HH:mm');

  List<_ImportItem> _items = [];
  int _unparsedCount = 0;
  Account? _selectedAccount;
  bool _reconcileBalance = true;
  bool _isSaving = false;
  int _savedCount = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialText != null && widget.initialText!.isNotEmpty) {
      _messageController.text = widget.initialText!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _parseRaw(widget.initialText!);
      });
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
        _items = [];
        _unparsedCount = 0;
      });
      return;
    }

    final service = NotificationParserService();
    final chunks = service.splitMessages(text);
    final parsed = service.parseMessages(text);

    setState(() {
      _items = parsed.map((p) => _ImportItem(parsed: p)).toList();
      // Chunks that produced nothing are worth surfacing, so the user knows
      // some of what they pasted was silently ignored.
      _unparsedCount = chunks.length - parsed.length;
      if (_unparsedCount < 0) _unparsedCount = 0;
    });

    _autoSelectAccount();
  }

  void _autoSelectAccount() {
    if (_selectedAccount != null) return;
    final accounts = context.read<AccountProvider>().accounts;
    if (accounts.isEmpty) return;

    final mpesa = accounts.firstWhere(
      (a) => a.type.toLowerCase() == 'mpesa',
      orElse: () => accounts.first,
    );
    setState(() => _selectedAccount = mpesa);
  }

  /// The balance we reconcile to: the stated balance on the *latest* selected
  /// message that carried one. Items are already oldest-first, so this is the
  /// last such entry in the list.
  double? get _reconciliationBalance {
    double? balance;
    for (final item in _items) {
      if (!item.selected) continue;
      if (item.parsed.carrierBalance != null) {
        balance = item.parsed.carrierBalance;
      }
    }
    return balance;
  }

  int get _selectedCount => _items.where((i) => i.selected).length;

  bool get _anyUndated => _items.any((i) => i.selected && !i.parsed.hasExplicitDate);

  Future<void> _handleImport() async {
    if (_selectedCount == 0) return;

    if (_selectedAccount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a funding source account')),
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _savedCount = 0;
    });

    final txProvider = context.read<TransactionProvider>();
    final accountProvider = context.read<AccountProvider>();
    final selected = _items.where((i) => i.selected).toList();
    final failures = <String>[];

    try {
      // Oldest first, so each write lands in true chronological order.
      for (final item in selected) {
        final p = item.parsed;
        final isExpense = p.type == 'expense' || p.type == 'loan_repayment';
        final isIncome = p.type == 'income' || p.type == 'loan_received';

        try {
          await txProvider.createTransaction(
            type: p.type,
            amount: p.amount,
            fromAccountId: isExpense ? _selectedAccount!.id : null,
            toAccountId: isIncome ? _selectedAccount!.id : null,
            categoryId: item.category?.id,
            merchant: p.merchantOrSender,
            description: p.description,
            transactionDate: p.timestamp,
          );

          // Carrier fees are separate money leaving the account.
          if (p.fee > 0 && isExpense) {
            await txProvider.createTransaction(
              type: 'expense',
              amount: p.fee,
              fromAccountId: _selectedAccount!.id,
              categoryId: item.category?.id,
              merchant: 'M-Pesa / Bank Fee',
              description: 'Transaction fee for ${p.referenceCode}',
              transactionDate: p.timestamp,
            );
          }

          setState(() => _savedCount += 1);
        } catch (e) {
          failures.add(p.referenceCode.isNotEmpty ? p.referenceCode : p.description);
        }
      }

      // Reconcile once, at the end, against the newest stated balance - not
      // once per message, which would thrash the account balance.
      final balance = _reconciliationBalance;
      if (_reconcileBalance && balance != null && failures.isEmpty) {
        await accountProvider.adjustBalance(
          accountId: _selectedAccount!.id,
          newBalance: balance,
          reason: 'Audited from carrier statement (bulk import)',
        );
      }

      if (!mounted) return;

      if (failures.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Imported $_savedCount transaction${_savedCount == 1 ? '' : 's'}'
              '${(_reconcileBalance && balance != null) ? ' and reconciled the balance' : ''}.',
            ),
            backgroundColor: BudgetMindColors.primary,
          ),
        );
        Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Imported $_savedCount, but ${failures.length} failed. '
              'Balance was left untouched.',
            ),
            backgroundColor: BudgetMindColors.danger,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = context.watch<AccountProvider>().accounts;
    final categories = context.watch<CategoryProvider>().categories;

    return Scaffold(
      appBar: AppBar(title: const Text('Import from SMS')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Paste your messages',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'One message or many. Separate them with a blank line or a line of '
              '"---". M-Pesa, Airtel Money and bank alerts are all understood.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: BudgetMindColors.textMuted),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _messageController,
              maxLines: 7,
              minLines: 4,
              onChanged: _parseRaw,
              decoration: InputDecoration(
                hintText:
                    'RK45HY7890 Confirmed. You have received Ksh2,500.00 from JOHN DOE...\n\n'
                    'TL99JK4412 Confirmed. Ksh450.00 paid to NAIVAS SUPERMARKET...',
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

            if (_items.isEmpty && _messageController.text.trim().isNotEmpty)
              _noticeBox(
                icon: Icons.info_outline,
                color: Colors.amber,
                text: 'Could not read a standard transaction from that text. '
                    'Check the message or add the transaction manually.',
              ),

            if (_unparsedCount > 0 && _items.isNotEmpty) ...[
              _noticeBox(
                icon: Icons.warning_amber_rounded,
                color: Colors.amber,
                text: '$_unparsedCount pasted block${_unparsedCount == 1 ? '' : 's'} '
                    'could not be read and will be skipped.',
              ),
              const SizedBox(height: 14),
            ],

            if (_items.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Found ${_items.length}  ·  $_selectedCount selected',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  TextButton(
                    onPressed: _isSaving
                        ? null
                        : () => setState(() {
                              final selectAll = _selectedCount != _items.length;
                              for (final i in _items) {
                                i.selected = selectAll;
                              }
                            }),
                    child: Text(
                      _selectedCount == _items.length ? 'Clear all' : 'Select all',
                      style: const TextStyle(color: BudgetMindColors.accent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Listed oldest first — the order they will be saved in.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: BudgetMindColors.textMuted, fontSize: 11),
              ),
              const SizedBox(height: 12),

              ..._items.map((item) => _buildItemCard(item, categories)),

              const SizedBox(height: 20),

              // Funding source
              Text('Funding Source Account',
                  style: Theme.of(context).textTheme.titleSmall),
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
                    hint: const Text('Select an account',
                        style: TextStyle(color: Colors.white70)),
                    dropdownColor: BudgetMindColors.surface,
                    items: accounts.map((acc) {
                      return DropdownMenuItem<Account>(
                        value: acc,
                        child: Row(
                          children: [
                            Text(acc.name,
                                style: const TextStyle(color: Colors.white)),
                            const Spacer(),
                            Text(
                              'KES ${acc.currentBalance.toStringAsFixed(0)}',
                              style: const TextStyle(
                                  color: BudgetMindColors.textMuted, fontSize: 12),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: _isSaving
                        ? null
                        : (acc) => setState(() => _selectedAccount = acc),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (_anyUndated)
                _noticeBox(
                  icon: Icons.schedule,
                  color: BudgetMindColors.accent,
                  text: 'Some messages had no date in the text. Those will be '
                      'saved with the current time.',
                ),

              // Reconciliation
              if (_reconciliationBalance != null && _selectedAccount != null) ...[
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: _reconcileBalance,
                  onChanged: _isSaving
                      ? null
                      : (val) => setState(() => _reconcileBalance = val ?? true),
                  contentPadding: EdgeInsets.zero,
                  activeColor: BudgetMindColors.primary,
                  title: Text(
                    'Reconcile ${_selectedAccount!.name} to '
                    'KES ${_reconciliationBalance!.toStringAsFixed(2)}',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Taken from the most recent selected message. '
                    'Current app balance: KES '
                    '${_selectedAccount!.currentBalance.toStringAsFixed(2)}',
                    style: const TextStyle(
                        fontSize: 11, color: BudgetMindColors.textMuted),
                  ),
                ),
              ],

              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed:
                      (_isSaving || _selectedCount == 0) ? null : _handleImport,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.download_done),
                  label: Text(
                    _isSaving
                        ? 'Importing $_savedCount of $_selectedCount...'
                        : 'Import $_selectedCount Selected',
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: BudgetMindColors.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ],
        ),
      ),
    );
  }

  Widget _noticeBox({
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: TextStyle(color: color, fontSize: 12, height: 1.35)),
          ),
        ],
      ),
    );
  }

  Widget _buildItemCard(_ImportItem item, List<Category> categories) {
    final p = item.parsed;
    final isIncome = p.type == 'income' || p.type == 'loan_received';
    final accent = isIncome ? BudgetMindColors.primary : BudgetMindColors.danger;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: BudgetMindColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.selected
              ? accent.withOpacity(0.35)
              : Colors.white.withOpacity(0.06),
        ),
      ),
      child: Column(
        children: [
          CheckboxListTile(
            value: item.selected,
            onChanged: _isSaving
                ? null
                : (v) => setState(() => item.selected = v ?? false),
            activeColor: BudgetMindColors.primary,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: const EdgeInsets.fromLTRB(6, 6, 14, 0),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    p.merchantOrSender,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${isIncome ? '+' : '-'}KES ${p.amount.toStringAsFixed(2)}',
                  style: TextStyle(
                      color: accent, fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        p.hasExplicitDate ? Icons.event_available : Icons.schedule,
                        size: 12,
                        color: p.hasExplicitDate
                            ? BudgetMindColors.textMuted
                            : BudgetMindColors.accent,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        p.hasExplicitDate
                            ? _dateFmt.format(p.timestamp)
                            : 'No date in message — will use now',
                        style: TextStyle(
                          fontSize: 11,
                          color: p.hasExplicitDate
                              ? BudgetMindColors.textMuted
                              : BudgetMindColors.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 10,
                    children: [
                      Text(p.type.toUpperCase(),
                          style: const TextStyle(
                              fontSize: 10,
                              color: BudgetMindColors.textMuted,
                              fontWeight: FontWeight.bold)),
                      if (p.referenceCode.isNotEmpty)
                        Text('Ref ${p.referenceCode}',
                            style: const TextStyle(
                                fontSize: 10, color: BudgetMindColors.textMuted)),
                      if (p.fee > 0)
                        Text('Fee KES ${p.fee.toStringAsFixed(2)}',
                            style: const TextStyle(
                                fontSize: 10, color: Colors.amber)),
                      if (p.carrierBalance != null)
                        Text('Bal KES ${p.carrierBalance!.toStringAsFixed(2)}',
                            style: const TextStyle(
                                fontSize: 10, color: BudgetMindColors.accent)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (item.selected)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: BudgetMindColors.bgDark.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<Category>(
                    value: item.category,
                    isExpanded: true,
                    isDense: true,
                    hint: Text(
                      'Category: ${p.suggestedCategory}',
                      style: const TextStyle(
                          color: BudgetMindColors.textMuted, fontSize: 12),
                    ),
                    dropdownColor: BudgetMindColors.surface,
                    items: categories
                        .map((cat) => DropdownMenuItem<Category>(
                              value: cat,
                              child: Text(cat.name,
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 12)),
                            ))
                        .toList(),
                    onChanged: _isSaving
                        ? null
                        : (cat) => setState(() => item.category = cat),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
