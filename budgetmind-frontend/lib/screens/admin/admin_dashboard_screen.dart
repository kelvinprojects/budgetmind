import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../services/api_service.dart';
import '../../theme/theme.dart';

/// Five-tab admin console. Each tab pulls its own data lazily on first open so
/// signing in does not fire five aggregations at once.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _signOut() async {
    await ApiService().clearAdminToken();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Console'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: _signOut,
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          indicatorColor: BudgetMindColors.primary,
          labelColor: BudgetMindColors.primary,
          unselectedLabelColor: BudgetMindColors.textMuted,
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Users'),
            Tab(text: 'Transactions'),
            Tab(text: 'Reports'),
            Tab(text: 'Settings'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _OverviewTab(),
          _UsersTab(),
          _TransactionsTab(),
          _ReportsTab(),
          _SettingsTab(),
        ],
      ),
    );
  }
}

// ============================================================== shared bits ==

final _money = NumberFormat.currency(locale: 'en_KE', symbol: 'KES ', decimalDigits: 0);
final _dateFmt = DateFormat('d MMM yyyy, HH:mm');

String _fmtMoney(dynamic v) => _money.format((v ?? 0) is num ? (v ?? 0) : 0);

String _fmtDate(dynamic raw) {
  if (raw == null) return '—';
  try {
    return _dateFmt.format(DateTime.parse(raw.toString()).toLocal());
  } catch (_) {
    return '—';
  }
}

/// Loading / error / empty scaffolding shared by every tab.
class _AsyncPane<T> extends StatelessWidget {
  final Future<T>? future;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;

  const _AsyncPane({
    required this.future,
    required this.builder,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off,
                      size: 40, color: BudgetMindColors.textMuted),
                  const SizedBox(height: 14),
                  Text(
                    'Could not load this data.',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${snapshot.error}',
                    style: const TextStyle(
                        color: BudgetMindColors.textMuted, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: Text('No data'));
        }
        return builder(snapshot.data as T);
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    this.color = BudgetMindColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BudgetMindColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 10),
          Text(
            value,
            style: BudgetMindTheme.dataStyle.copyWith(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(color: BudgetMindColors.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

// ================================================================= Overview ==

class _OverviewTab extends StatefulWidget {
  const _OverviewTab();

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab>
    with AutomaticKeepAliveClientMixin {
  Future<Map<String, dynamic>>? _future;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() => _future = ApiService().getAdminStats());

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _AsyncPane<Map<String, dynamic>>(
      future: _future,
      onRetry: _load,
      builder: (stats) => RefreshIndicator(
        onRefresh: () async => _load(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.5,
              children: [
                _StatCard(
                  label: 'Total users',
                  value: '${stats['totalUsers'] ?? 0}',
                  icon: Icons.people_outline,
                ),
                _StatCard(
                  label: 'New (last 7 days)',
                  value: '${stats['newUsersLast7Days'] ?? 0}',
                  icon: Icons.person_add_outlined,
                  color: BudgetMindColors.accent,
                ),
                _StatCard(
                  label: 'Transactions',
                  value: '${stats['totalTransactions'] ?? 0}',
                  icon: Icons.receipt_long_outlined,
                ),
                _StatCard(
                  label: 'Last 24 hours',
                  value: '${stats['transactionsLast24h'] ?? 0}',
                  icon: Icons.schedule,
                  color: BudgetMindColors.accent,
                ),
                _StatCard(
                  label: 'Money in',
                  value: _fmtMoney(stats['totalMoneyIn']),
                  icon: Icons.arrow_downward,
                ),
                _StatCard(
                  label: 'Money out',
                  value: _fmtMoney(stats['totalMoneyOut']),
                  icon: Icons.arrow_upward,
                  color: BudgetMindColors.danger,
                ),
                _StatCard(
                  label: 'Net flow',
                  value: _fmtMoney(stats['netFlow']),
                  icon: Icons.swap_vert,
                  color: ((stats['netFlow'] ?? 0) as num) < 0
                      ? BudgetMindColors.danger
                      : BudgetMindColors.primary,
                ),
                _StatCard(
                  label: 'Avg balance / user',
                  value: _fmtMoney(stats['averageBalancePerUser']),
                  icon: Icons.account_balance_wallet_outlined,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: BudgetMindColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.06)),
              ),
              child: Column(
                children: [
                  _kv('Accounts tracked', '${stats['totalAccounts'] ?? 0}'),
                  _kv('Categories', '${stats['totalCategories'] ?? 0}'),
                  _kv('Pending transactions', '${stats['pendingTransactions'] ?? 0}'),
                  _kv('Users with a PIN set', '${stats['usersWithPin'] ?? 0}'),
                  _kv('Combined balance',
                      _fmtMoney(stats['totalBalanceAcrossUsers'])),
                  _kv('Generated', _fmtDate(stats['generatedAt'])),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k,
                style:
                    const TextStyle(color: BudgetMindColors.textMuted, fontSize: 13)),
            Text(v,
                style: const TextStyle(
                    color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

// ==================================================================== Users ==

class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> with AutomaticKeepAliveClientMixin {
  final _searchController = TextEditingController();
  Future<List<Map<String, dynamic>>>? _future;
  String _search = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _load() => setState(
      () => _future = ApiService().getAdminUsers(search: _search, limit: 100));

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search name, email, username or phone',
              prefixIcon: const Icon(Icons.search, size: 20),
              filled: true,
              fillColor: BudgetMindColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              suffixIcon: _search.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _search = '');
                        _load();
                      },
                    )
                  : null,
            ),
            onSubmitted: (v) {
              setState(() => _search = v.trim());
              _load();
            },
          ),
        ),
        Expanded(
          child: _AsyncPane<List<Map<String, dynamic>>>(
            future: _future,
            onRetry: _load,
            builder: (users) {
              if (users.isEmpty) {
                return const Center(
                  child: Text('No users matched.',
                      style: TextStyle(color: BudgetMindColors.textMuted)),
                );
              }
              return RefreshIndicator(
                onRefresh: () async => _load(),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final u = users[i];
                    final name = (u['fullName'] ?? '').toString();
                    final handle = (u['username'] ?? '').toString();

                    return Container(
                      decoration: BoxDecoration(
                        color: BudgetMindColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withOpacity(0.06)),
                      ),
                      child: ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        leading: CircleAvatar(
                          backgroundColor:
                              BudgetMindColors.primary.withOpacity(0.18),
                          child: Text(
                            name.isNotEmpty ? name[0].toUpperCase() : '?',
                            style: const TextStyle(
                                color: BudgetMindColors.primary,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                        title: Text(
                          name.isEmpty ? '(no name)' : name,
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 3),
                            Text(
                              handle.isNotEmpty
                                  ? '@$handle  ·  ${u['email']}'
                                  : '${u['email']}',
                              style: const TextStyle(
                                  color: BudgetMindColors.textMuted, fontSize: 12),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${u['accountCount'] ?? 0} accounts  ·  '
                              '${u['transactionCount'] ?? 0} txns  ·  '
                              '${_fmtMoney(u['totalBalance'])}',
                              style: const TextStyle(
                                  color: BudgetMindColors.accent, fontSize: 11),
                            ),
                          ],
                        ),
                        trailing: const Icon(Icons.chevron_right,
                            color: BudgetMindColors.textMuted),
                        onTap: () => _openDetail(u),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _openDetail(Map<String, dynamic> user) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: BudgetMindColors.bgDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _UserDetailSheet(userId: user['id'].toString()),
    );
  }
}

class _UserDetailSheet extends StatefulWidget {
  final String userId;
  const _UserDetailSheet({required this.userId});

  @override
  State<_UserDetailSheet> createState() => _UserDetailSheetState();
}

class _UserDetailSheetState extends State<_UserDetailSheet> {
  Future<Map<String, dynamic>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() =>
      setState(() => _future = ApiService().getAdminUserDetail(widget.userId));

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      builder: (context, scrollController) {
        return _AsyncPane<Map<String, dynamic>>(
          future: _future,
          onRetry: _load,
          builder: (data) {
            final user = Map<String, dynamic>.from(data['user'] as Map);
            final accounts = (data['accounts'] ?? []) as List;
            final txns = (data['transactions'] ?? []) as List;
            final cycles = (data['cycles'] ?? []) as List;

            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: BudgetMindColors.textMuted,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  (user['fullName'] ?? '(no name)').toString(),
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  '${user['email']}'
                  '${(user['username'] ?? '').toString().isNotEmpty ? '  ·  @${user['username']}' : ''}',
                  style: const TextStyle(
                      color: BudgetMindColors.textMuted, fontSize: 13),
                ),
                const SizedBox(height: 20),

                _section('Accounts (${accounts.length})'),
                if (accounts.isEmpty)
                  _muted('No accounts yet.')
                else
                  ...accounts.map((a) {
                    final acc = Map<String, dynamic>.from(a as Map);
                    return _row(
                      acc['name']?.toString() ?? '—',
                      _fmtMoney(acc['current_balance']),
                      subtitle: acc['type']?.toString(),
                    );
                  }),

                const SizedBox(height: 18),
                _section('Budget cycles (${cycles.length})'),
                if (cycles.isEmpty)
                  _muted('No budget cycles set up.')
                else
                  ...cycles.take(5).map((c) {
                    final cy = Map<String, dynamic>.from(c as Map);
                    return _row(
                      '${_fmtDate(cy['start_date'])} → ${_fmtDate(cy['end_date'])}',
                      _fmtMoney(cy['budget_amount']),
                      subtitle: cy['status']?.toString(),
                    );
                  }),

                const SizedBox(height: 18),
                _section('Recent transactions (${txns.length})'),
                if (txns.isEmpty)
                  _muted('No transactions recorded.')
                else
                  ...txns.take(25).map((t) {
                    final tx = Map<String, dynamic>.from(t as Map);
                    final type = tx['type']?.toString() ?? '';
                    final isOut = type == 'expense' || type == 'loan_repayment';
                    return _row(
                      tx['merchant']?.toString() ??
                          tx['description']?.toString() ??
                          type,
                      '${isOut ? '-' : '+'}${_fmtMoney(tx['amount'])}',
                      subtitle:
                          '$type  ·  ${_fmtDate(tx['transaction_date'])}',
                      valueColor: isOut
                          ? BudgetMindColors.danger
                          : BudgetMindColors.primary,
                    );
                  }),
                const SizedBox(height: 24),
              ],
            );
          },
        );
      },
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          title,
          style: const TextStyle(
            color: BudgetMindColors.primary,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      );

  Widget _muted(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(text,
            style: const TextStyle(color: BudgetMindColors.textMuted, fontSize: 12)),
      );

  Widget _row(String label, String value, {String? subtitle, Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                if (subtitle != null && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          color: BudgetMindColors.textMuted, fontSize: 11)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================= Transactions ==

class _TransactionsTab extends StatefulWidget {
  const _TransactionsTab();

  @override
  State<_TransactionsTab> createState() => _TransactionsTabState();
}

class _TransactionsTabState extends State<_TransactionsTab>
    with AutomaticKeepAliveClientMixin {
  Future<List<Map<String, dynamic>>>? _future;
  String? _type;
  String? _status;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() => _future =
      ApiService().getAdminTransactions(type: _type, status: _status, limit: 150));

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: [
              _chip('All', _type == null && _status == null, () {
                setState(() {
                  _type = null;
                  _status = null;
                });
                _load();
              }),
              _chip('Expense', _type == 'expense', () {
                setState(() => _type = _type == 'expense' ? null : 'expense');
                _load();
              }),
              _chip('Income', _type == 'income', () {
                setState(() => _type = _type == 'income' ? null : 'income');
                _load();
              }),
              _chip('Transfer', _type == 'transfer', () {
                setState(() => _type = _type == 'transfer' ? null : 'transfer');
                _load();
              }),
              _chip('Pending', _status == 'pending', () {
                setState(() => _status = _status == 'pending' ? null : 'pending');
                _load();
              }),
            ],
          ),
        ),
        Expanded(
          child: _AsyncPane<List<Map<String, dynamic>>>(
            future: _future,
            onRetry: _load,
            builder: (txns) {
              if (txns.isEmpty) {
                return const Center(
                  child: Text('No transactions match these filters.',
                      style: TextStyle(color: BudgetMindColors.textMuted)),
                );
              }
              return RefreshIndicator(
                onRefresh: () async => _load(),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: txns.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, color: Colors.white10),
                  itemBuilder: (context, i) {
                    final t = txns[i];
                    final type = t['type']?.toString() ?? '';
                    final isOut = type == 'expense' || type == 'loan_repayment';

                    return ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      dense: true,
                      title: Text(
                        t['merchant']?.toString() ??
                            t['description']?.toString() ??
                            type,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${t['user_email'] ?? 'unknown'}  ·  '
                        '${_fmtDate(t['transaction_date'])}',
                        style: const TextStyle(
                            color: BudgetMindColors.textMuted, fontSize: 11),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${isOut ? '-' : '+'}${_fmtMoney(t['amount'])}',
                            style: TextStyle(
                              color: isOut
                                  ? BudgetMindColors.danger
                                  : BudgetMindColors.primary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            t['status']?.toString() ?? '',
                            style: const TextStyle(
                                color: BudgetMindColors.textMuted, fontSize: 10),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _chip(String label, bool active, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: FilterChip(
          label: Text(label),
          selected: active,
          onSelected: (_) => onTap(),
          backgroundColor: BudgetMindColors.surface,
          selectedColor: BudgetMindColors.primary.withOpacity(0.25),
          labelStyle: TextStyle(
            color: active ? BudgetMindColors.primary : BudgetMindColors.textMuted,
            fontSize: 12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: active
                  ? BudgetMindColors.primary.withOpacity(0.5)
                  : Colors.white.withOpacity(0.08),
            ),
          ),
        ),
      );
}

// ================================================================== Reports ==

class _ReportsTab extends StatefulWidget {
  const _ReportsTab();

  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab>
    with AutomaticKeepAliveClientMixin {
  Future<Map<String, dynamic>>? _future;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() => _future = ApiService().getAdminReports());

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _AsyncPane<Map<String, dynamic>>(
      future: _future,
      onRetry: _load,
      builder: (r) {
        final spend = Map<String, dynamic>.from((r['spend'] ?? {}) as Map);
        final income = Map<String, dynamic>.from((r['income'] ?? {}) as Map);
        final averages = Map<String, dynamic>.from((r['averages'] ?? {}) as Map);
        final trend = (r['dailyTrend'] ?? []) as List;
        final failed = (r['failedTransactions'] ?? []) as List;
        final logs = (r['loginLogs'] ?? []) as List;

        final maxSpend = trend.fold<double>(1, (m, e) {
          final v = ((e as Map)['spent'] ?? 0) as num;
          return v.toDouble() > m ? v.toDouble() : m;
        });

        return RefreshIndicator(
          onRefresh: () async => _load(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _card('Spend', [
                _kv('Today', _fmtMoney(spend['today'])),
                _kv('This week', _fmtMoney(spend['week'])),
                _kv('This month', _fmtMoney(spend['month'])),
              ]),
              const SizedBox(height: 12),
              _card('Income', [
                _kv('Today', _fmtMoney(income['today'])),
                _kv('This week', _fmtMoney(income['week'])),
                _kv('This month', _fmtMoney(income['month'])),
              ]),
              const SizedBox(height: 12),
              _card('Averages', [
                _kv('Daily spend this week',
                    _fmtMoney(averages['dailySpendThisWeek'])),
                _kv('Spend per user this month',
                    _fmtMoney(averages['spendPerUserThisMonth'])),
                _kv('Average transaction',
                    _fmtMoney(averages['transactionValue'])),
              ]),

              const SizedBox(height: 12),
              if (trend.isNotEmpty)
                _card('Spend, last 7 days', [
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 110,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: trend.map((e) {
                        final row = Map<String, dynamic>.from(e as Map);
                        final v = ((row['spent'] ?? 0) as num).toDouble();
                        final h = (v / maxSpend) * 80;
                        final day = (row['date'] ?? '').toString();
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              width: 22,
                              height: h < 3 ? 3 : h,
                              decoration: BoxDecoration(
                                color: BudgetMindColors.primary.withOpacity(0.75),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              day.length >= 10 ? day.substring(8) : day,
                              style: const TextStyle(
                                  color: BudgetMindColors.textMuted, fontSize: 10),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ]),

              const SizedBox(height: 12),
              _card('Problems', [
                _kv('Failed / pending transactions',
                    '${r['failedTransactionCount'] ?? 0}'),
                _kv('Failed logins (24h)', '${r['failedLoginsLast24h'] ?? 0}'),
              ]),

              if (failed.isNotEmpty) ...[
                const SizedBox(height: 12),
                _card(
                  'Stuck transactions',
                  failed.take(10).map((f) {
                    final t = Map<String, dynamic>.from(f as Map);
                    return _kv(
                      '${t['type']}  ·  ${_fmtDate(t['transaction_date'])}',
                      _fmtMoney(t['amount']),
                    );
                  }).toList(),
                ),
              ],

              if (logs.isNotEmpty) ...[
                const SizedBox(height: 12),
                _card(
                  'Recent sign-in activity',
                  logs.take(15).map((l) {
                    final log = Map<String, dynamic>.from(l as Map);
                    final ok = log['success'] == true;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Icon(
                            ok ? Icons.check_circle_outline : Icons.cancel_outlined,
                            size: 14,
                            color: ok
                                ? BudgetMindColors.primary
                                : BudgetMindColors.danger,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${log['email'] ?? 'unknown'}  ·  ${log['event']}'
                              '${log['scope'] == 'admin' ? '  [admin]' : ''}',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 12),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            _fmtDate(log['created_at']),
                            style: const TextStyle(
                                color: BudgetMindColors.textMuted, fontSize: 10),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _card(String title, List<Widget> children) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: BudgetMindColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.06)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    color: BudgetMindColors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13)),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      );

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(k,
                  style: const TextStyle(
                      color: BudgetMindColors.textMuted, fontSize: 12)),
            ),
            const SizedBox(width: 10),
            Text(v,
                style: const TextStyle(
                    color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

// ================================================================= Settings ==

class _SettingsTab extends StatefulWidget {
  const _SettingsTab();

  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab>
    with AutomaticKeepAliveClientMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _otpController = TextEditingController();

  bool _isBusy = false;
  String? _message;
  bool _isError = false;
  bool _usingSeedCredentials = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  /// Reads the admin profile purely to decide whether the "still on the
  /// bootstrap credentials" warning applies.
  Future<void> _loadProfile() async {
    try {
      final admin = await ApiService().getAdminProfile();
      if (!mounted) return;
      setState(() => _usingSeedCredentials = admin['usingSeedCredentials'] == true);
    } catch (_) {
      // Non-fatal: the settings form still works without the banner.
    }
  }

  Future<void> _save() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final otp = _otpController.text.trim();

    if (email.isEmpty && password.isEmpty && otp.isEmpty) {
      setState(() {
        _isError = true;
        _message = 'Change at least one field before saving.';
      });
      return;
    }

    if (otp.isNotEmpty && !RegExp(r'^\d{4,8}$').hasMatch(otp)) {
      setState(() {
        _isError = true;
        _message = 'OTP must be 4 to 8 digits.';
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _message = null;
    });

    try {
      await ApiService().updateAdminCredentials(
        email: email.isEmpty ? null : email,
        password: password.isEmpty ? null : password,
        otp: otp.isEmpty ? null : otp,
      );
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _isError = false;
        _usingSeedCredentials = false;
        _message = 'Saved. Use the new details next time you sign in.';
        _emailController.clear();
        _passwordController.clear();
        _otpController.clear();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _isError = true;
        _message = 'Could not update credentials: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_usingSeedCredentials) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.amber.withOpacity(0.3)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'This console is still on its bootstrap credentials. A fixed '
                    'OTP is a second password, not a second factor - change all '
                    'three values below before real users are on this system.',
                    style: TextStyle(color: Colors.amber, fontSize: 12, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        Text(
          'Change admin credentials',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'Leave a field blank to keep its current value.',
          style: TextStyle(color: BudgetMindColors.textMuted, fontSize: 12),
        ),
        const SizedBox(height: 18),

        TextField(
          controller: _emailController,
          enabled: !_isBusy,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'New admin email',
            prefixIcon: Icon(Icons.alternate_email, size: 20),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _passwordController,
          enabled: !_isBusy,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'New password',
            prefixIcon: Icon(Icons.lock_outline, size: 20),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _otpController,
          enabled: !_isBusy,
          keyboardType: TextInputType.number,
          maxLength: 8,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'New OTP (4-8 digits)',
            counterText: '',
            prefixIcon: Icon(Icons.pin_outlined, size: 20),
          ),
        ),

        if (_message != null) ...[
          const SizedBox(height: 14),
          Text(
            _message!,
            style: TextStyle(
              color: _isError ? BudgetMindColors.danger : BudgetMindColors.primary,
              fontSize: 13,
            ),
          ),
        ],

        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _isBusy ? null : _save,
            icon: _isBusy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: Text(_isBusy ? 'Saving...' : 'Save credentials'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
              backgroundColor: BudgetMindColors.primary,
            ),
          ),
        ),
      ],
    );
  }
}
