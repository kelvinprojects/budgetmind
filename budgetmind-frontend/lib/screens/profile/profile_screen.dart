import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../services/api_service.dart';
import '../../services/sync_service.dart';
import '../../theme/theme.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _handleLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BudgetMindColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Sign Out'),
        content: const Text(
          'Are you sure you want to sign out of your BudgetMind account on this device?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel', style: TextStyle(color: BudgetMindColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: BudgetMindColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final authService = context.read<AuthService>();
      final apiService = ApiService();

      await apiService.clearToken();
      await authService.signOut();

      if (context.mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = context.watch<AuthService>();
    final syncService = context.watch<SyncService>();
    final user = authService.currentUser;
    final email = user?.email ?? 'user@budgetmind.app';
    final displayName = user?.displayName ?? email.split('@')[0];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile & Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // User Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1F352B), Color(0xFF14241C)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: BudgetMindColors.primary.withOpacity(0.35)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: BudgetMindColors.primary.withOpacity(0.25),
                  child: Text(
                    displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: BudgetMindColors.primary),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: const TextStyle(fontSize: 13, color: BudgetMindColors.textMuted),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: BudgetMindColors.primary.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Currency: KES (Kenyan Shilling)',
                          style: TextStyle(fontSize: 10, color: BudgetMindColors.primary, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Sync Engine Status Tile
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: BudgetMindColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.06)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: syncService.isSyncing
                        ? Colors.amber.withOpacity(0.15)
                        : BudgetMindColors.primary.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    syncService.isSyncing ? Icons.sync : Icons.cloud_done,
                    color: syncService.isSyncing ? Colors.amber : BudgetMindColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        syncService.isSyncing
                            ? 'Synchronizing...'
                            : (syncService.pendingCount > 0
                                ? '${syncService.pendingCount} Pending Offline Mutations'
                                : 'All Data Synchronized'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Cloud & local SQLite database active',
                        style: TextStyle(fontSize: 11, color: BudgetMindColors.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh, color: BudgetMindColors.primary),
                  tooltip: 'Sync Now',
                  onPressed: syncService.isSyncing ? null : () => syncService.syncAll(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Quick Navigation Menu
          _buildSettingsTile(
            context,
            icon: Icons.account_balance_wallet,
            title: 'Funding Sources',
            subtitle: 'Manage M-Pesa lines, bank accounts, cash wallets',
            onTap: () => Navigator.of(context).pushNamed('/accounts'),
          ),
          _buildSettingsTile(
            context,
            icon: Icons.receipt_long,
            title: 'SMS & Raw Message Parser',
            subtitle: 'Paste transaction text to audit carrier balance',
            onTap: () => Navigator.of(context).pushNamed('/parse-message'),
          ),
          _buildSettingsTile(
            context,
            icon: Icons.picture_as_pdf,
            title: 'Financial Statements (PDF)',
            subtitle: 'Export audited statement reports',
            onTap: () => Navigator.of(context).pushNamed('/statements'),
          ),
          _buildSettingsTile(
            context,
            icon: Icons.category,
            title: 'Custom Categories',
            subtitle: 'Add or customize spending categories',
            onTap: () => Navigator.of(context).pushNamed('/categories'),
          ),
          const SizedBox(height: 32),

          // Logout Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: BudgetMindColors.surface,
                foregroundColor: BudgetMindColors.danger,
                padding: const EdgeInsets.symmetric(vertical: 16),
                side: BorderSide(color: BudgetMindColors.danger.withOpacity(0.4)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => _handleLogout(context),
              icon: const Icon(Icons.logout, color: BudgetMindColors.danger),
              label: const Text(
                'Sign Out of BudgetMind',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSettingsTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: BudgetMindColors.primary.withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: BudgetMindColors.primary, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11, color: BudgetMindColors.textMuted)),
        trailing: const Icon(Icons.chevron_right, size: 18, color: BudgetMindColors.textMuted),
      ),
    );
  }
}
