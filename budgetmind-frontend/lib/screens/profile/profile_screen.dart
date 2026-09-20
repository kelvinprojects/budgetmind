import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../../services/api_service.dart';
import '../../services/biometric_service.dart';
import '../../services/sync_service.dart';
import '../../theme/theme.dart';

/// Profile and settings. The identity card at the top flips between a
/// read-only summary and an editable form; everything else stays put.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _fullNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _currencyController = TextEditingController();

  User? _user;
  bool _isEditing = false;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _usernameController.dispose();
    _phoneController.dispose();
    _currencyController.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    final api = ApiService();

    // Show the cached copy straight away, then refresh from the server.
    final cached = await api.getCachedUser();
    if (cached != null && mounted) {
      setState(() {
        _user = cached;
        _isLoading = false;
      });
      _fillControllers(cached);
    }

    try {
      final fresh = await api.getCurrentUser();
      if (!mounted) return;
      setState(() {
        _user = fresh;
        _isLoading = false;
      });
      if (!_isEditing) _fillControllers(fresh);
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _fillControllers(User u) {
    _fullNameController.text = u.fullName;
    _usernameController.text = u.username;
    _phoneController.text = u.phoneNumber;
    _currencyController.text = u.preferredCurrency;
  }

  void _startEditing() {
    if (_user != null) _fillControllers(_user!);
    setState(() => _isEditing = true);
  }

  void _cancelEditing() {
    if (_user != null) _fillControllers(_user!);
    setState(() => _isEditing = false);
  }

  Future<void> _save() async {
    final username = _usernameController.text.trim().toLowerCase();

    if (_fullNameController.text.trim().length < 2) {
      _toast('Your name needs at least two characters.', isError: true);
      return;
    }
    if (username.isNotEmpty && !RegExp(r'^[a-z0-9_.]{3,30}$').hasMatch(username)) {
      _toast(
        'Usernames are 3-30 characters: lowercase letters, numbers, dots and underscores.',
        isError: true,
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final updated = await ApiService().updateProfile(
        fullName: _fullNameController.text.trim(),
        username: username,
        phoneNumber: _phoneController.text.trim(),
        preferredCurrency: _currencyController.text.trim().toUpperCase(),
      );

      if (!mounted) return;
      setState(() {
        _user = updated;
        _isEditing = false;
        _isSaving = false;
      });
      _toast('Profile updated.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);

      // The backend returns 409 with a readable reason for a taken username
      // or email, so surface it rather than a generic failure.
      final message = e.toString().contains('409')
          ? 'That username is already taken. Try another.'
          : 'Could not save your changes. Check your connection.';
      _toast(message, isError: true);
    }
  }

  void _toast(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? BudgetMindColors.danger : BudgetMindColors.primary,
      ),
    );
  }

  Future<void> _handleLogout() async {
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
            child: const Text('Cancel',
                style: TextStyle(color: BudgetMindColors.textMuted)),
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

    if (confirmed != true || !mounted) return;

    await ApiService().clearToken();
    if (!mounted) return;
    await context.read<AuthService>().signOut();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }

  Future<void> _toggleBiometrics(bool value) async {
    final biometrics = context.read<BiometricService>();
    final ok = await biometrics.setEnabled(value);
    if (!mounted) return;

    if (!ok && value) {
      _toast(biometrics.lastError ?? 'Could not enable biometric unlock.',
          isError: true);
    }
  }

  Future<void> _changePin() async {
    Navigator.of(context).pushNamed('/pin-setup');
  }

  @override
  Widget build(BuildContext context) {
    final syncService = context.watch<SyncService>();
    final biometrics = context.watch<BiometricService>();
    final firebaseUser = context.watch<AuthService>().currentUser;

    final email = _user?.email ?? firebaseUser?.email ?? 'user@budgetmind.app';
    final displayName = (_user?.fullName.isNotEmpty ?? false)
        ? _user!.fullName
        : (firebaseUser?.displayName ?? email.split('@')[0]);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadUser,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _isEditing
                      ? _buildEditForm()
                      : _buildIdentityCard(displayName, email),
                  const SizedBox(height: 24),
                  _buildSecuritySection(biometrics),
                  const SizedBox(height: 20),
                  _buildSyncTile(syncService),
                  const SizedBox(height: 20),
                  _buildSettingsTile(
                    icon: Icons.account_balance_wallet,
                    title: 'Funding Sources',
                    subtitle: 'Manage M-Pesa lines, bank accounts, cash wallets',
                    onTap: () => Navigator.of(context).pushNamed('/accounts'),
                  ),
                  _buildSettingsTile(
                    icon: Icons.receipt_long,
                    title: 'SMS & Raw Message Parser',
                    subtitle: 'Paste one or many messages to import and audit',
                    onTap: () => Navigator.of(context).pushNamed('/parse-message'),
                  ),
                  _buildSettingsTile(
                    icon: Icons.picture_as_pdf,
                    title: 'Financial Statements (PDF)',
                    subtitle: 'Export audited statement reports',
                    onTap: () => Navigator.of(context).pushNamed('/statements'),
                  ),
                  _buildSettingsTile(
                    icon: Icons.category,
                    title: 'Custom Categories',
                    subtitle: 'Add or customize spending categories',
                    onTap: () => Navigator.of(context).pushNamed('/categories'),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: BudgetMindColors.surface,
                        foregroundColor: BudgetMindColors.danger,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        side: BorderSide(
                            color: BudgetMindColors.danger.withOpacity(0.4)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _handleLogout,
                      icon: const Icon(Icons.logout, color: BudgetMindColors.danger),
                      label: const Text(
                        'Sign Out of BudgetMind',
                        style:
                            TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }

  // --------------------------------------------------------- identity card --

  Widget _buildIdentityCard(String displayName, String email) {
    final username = _user?.username ?? '';
    final phone = _user?.phoneNumber ?? '';
    final currency = _user?.preferredCurrency ?? 'KES';

    return Container(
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
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: BudgetMindColors.primary.withOpacity(0.25),
                child: Text(
                  displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
                  style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: BudgetMindColors.primary),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white),
                    ),
                    if (username.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text('@$username',
                          style: const TextStyle(
                              fontSize: 13,
                              color: BudgetMindColors.accent,
                              fontWeight: FontWeight.w600)),
                    ],
                    const SizedBox(height: 4),
                    Text(email,
                        style: const TextStyle(
                            fontSize: 13, color: BudgetMindColors.textMuted)),
                    if (phone.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(phone,
                          style: const TextStyle(
                              fontSize: 12, color: BudgetMindColors.textMuted)),
                    ],
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: BudgetMindColors.primary.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Currency: $currency',
                        style: const TextStyle(
                            fontSize: 10,
                            color: BudgetMindColors.primary,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _startEditing,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit Profile'),
              style: OutlinedButton.styleFrom(
                foregroundColor: BudgetMindColors.primary,
                side: BorderSide(color: BudgetMindColors.primary.withOpacity(0.5)),
                shape:
                    RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- edit form --

  Widget _buildEditForm() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: BudgetMindColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BudgetMindColors.primary.withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Edit your details',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 4),
          const Text(
            'Your email is managed by your sign-in provider and cannot be changed here.',
            style: TextStyle(fontSize: 11, color: BudgetMindColors.textMuted),
          ),
          const SizedBox(height: 18),

          TextField(
            controller: _fullNameController,
            enabled: !_isSaving,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Full name',
              prefixIcon: Icon(Icons.person_outline, size: 20),
            ),
          ),
          const SizedBox(height: 14),

          TextField(
            controller: _usernameController,
            enabled: !_isSaving,
            decoration: const InputDecoration(
              labelText: 'Username (optional)',
              hintText: 'e.g. kelvin_m',
              prefixIcon: Icon(Icons.alternate_email, size: 20),
              helperText: 'Shown in greetings. Lowercase letters, numbers, . and _',
              helperMaxLines: 2,
            ),
          ),
          const SizedBox(height: 14),

          TextField(
            controller: _phoneController,
            enabled: !_isSaving,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Phone number',
              prefixIcon: Icon(Icons.phone_outlined, size: 20),
            ),
          ),
          const SizedBox(height: 14),

          TextField(
            controller: _currencyController,
            enabled: !_isSaving,
            textCapitalization: TextCapitalization.characters,
            maxLength: 5,
            decoration: const InputDecoration(
              labelText: 'Preferred currency',
              counterText: '',
              prefixIcon: Icon(Icons.payments_outlined, size: 20),
            ),
          ),

          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _isSaving ? null : _cancelEditing,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    foregroundColor: BudgetMindColors.textMuted,
                    side: BorderSide(color: Colors.white.withOpacity(0.15)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _save,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.check, size: 18),
                  label: Text(_isSaving ? 'Saving...' : 'Save Changes'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: BudgetMindColors.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- security --

  Widget _buildSecuritySection(BiometricService biometrics) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BudgetMindColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Security',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: BudgetMindColors.primary)),
          const SizedBox(height: 10),

          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.pin_outlined,
                color: BudgetMindColors.primary, size: 22),
            title: const Text('App PIN',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            subtitle: Text(
              (_user?.hasPin ?? false)
                  ? 'A 6-digit PIN unlocks the app'
                  : 'No PIN set yet',
              style: const TextStyle(
                  fontSize: 11, color: BudgetMindColors.textMuted),
            ),
            trailing: TextButton(
              onPressed: _changePin,
              child: Text((_user?.hasPin ?? false) ? 'Change' : 'Set up'),
            ),
          ),

          if (biometrics.isAvailable && biometrics.isEnrolled)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: biometrics.isEnabled,
              activeColor: BudgetMindColors.primary,
              onChanged: _toggleBiometrics,
              secondary: const Icon(Icons.fingerprint,
                  color: BudgetMindColors.primary, size: 22),
              title: const Text('Biometric unlock',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              subtitle: const Text(
                'Use your fingerprint or face instead of the PIN',
                style: TextStyle(fontSize: 11, color: BudgetMindColors.textMuted),
              ),
            )
          else
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.fingerprint,
                  color: BudgetMindColors.textMuted, size: 22),
              title: Text('Biometric unlock',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              subtitle: Text(
                'Not available - no fingerprint or face is registered on this device',
                style: TextStyle(fontSize: 11, color: BudgetMindColors.textMuted),
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ sync --

  Widget _buildSyncTile(SyncService syncService) {
    return Container(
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
              color:
                  syncService.isSyncing ? Colors.amber : BudgetMindColors.primary,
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
                  style:
                      const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Cloud & local SQLite database active',
                  style:
                      TextStyle(fontSize: 11, color: BudgetMindColors.textMuted),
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
    );
  }

  Widget _buildSettingsTile({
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
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text(subtitle,
            style:
                const TextStyle(fontSize: 11, color: BudgetMindColors.textMuted)),
        trailing: const Icon(Icons.chevron_right,
            size: 18, color: BudgetMindColors.textMuted),
      ),
    );
  }
}
