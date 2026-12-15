import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_providers.dart';
import '../../core/theme/paxi_theme.dart';
import '../../core/widgets/paxi_components.dart';
import '../auth/data/auth_repository.dart';
import '../auth/domain/paxi_profile.dart';
import '../admin/admin_ai_assistant_page.dart';
import '../admin/content_rights_page.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final _displayNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  String? _loadedProfileId;
  bool _savingProfile = false;
  bool _changingPassword = false;
  bool _deletingAccount = false;
  String? _notice;
  bool _noticeIsError = false;

  PaxiAuthRepository? get _repository {
    final client = ref.read(supabaseClientProvider);
    return client == null ? null : PaxiAuthRepository(client);
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _phoneController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _setNotice(String message, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _notice = message;
      _noticeIsError = error;
    });
  }

  void _applyProfile(PaxiProfile profile) {
    if (_loadedProfileId == profile.id) return;
    _loadedProfileId = profile.id;
    _displayNameController.text = profile.displayName ?? '';
    _phoneController.text = profile.phone ?? '';
  }

  Future<void> _saveProfile() async {
    final repository = _repository;
    if (repository == null || _savingProfile) return;
    setState(() {
      _savingProfile = true;
      _notice = null;
    });
    try {
      await repository.updateMyProfile(
        displayName: _displayNameController.text,
        phone: _phoneController.text,
      );
      ref.invalidate(paxiProfileProvider);
      _setNotice('Your profile has been updated.');
    } catch (error) {
      _setNotice(
        friendlyAuthError(error, fallback: 'Your profile could not be saved.'),
        error: true,
      );
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _changePassword() async {
    final repository = _repository;
    if (repository == null || _changingPassword) return;
    final current = _currentPasswordController.text;
    final next = _newPasswordController.text;
    if (current.isEmpty) {
      _setNotice('Enter your current password first.', error: true);
      return;
    }
    if (next.length < 8) {
      _setNotice(
        'Your new password must contain at least 8 characters.',
        error: true,
      );
      return;
    }
    if (next != _confirmPasswordController.text) {
      _setNotice('The new passwords do not match.', error: true);
      return;
    }
    setState(() {
      _changingPassword = true;
      _notice = null;
    });
    try {
      await repository.changePassword(
        currentPassword: current,
        newPassword: next,
      );
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      _setNotice('Your password has been changed successfully.');
    } catch (error) {
      _setNotice(
        friendlyAuthError(
          error,
          fallback: 'Your password could not be changed.',
        ),
        error: true,
      );
    } finally {
      if (mounted) setState(() => _changingPassword = false);
    }
  }

  Future<void> _signOut() async {
    final repository = _repository;
    if (repository == null) return;
    try {
      await repository.signOut();
    } catch (error) {
      _setNotice(
        friendlyAuthError(error, fallback: 'Could not sign out. Try again.'),
        error: true,
      );
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your PAXI account?'),
        content: const Text(
          'This permanently deletes your account and associated account data. '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PaxiColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final repository = _repository;
    if (repository == null) return;
    setState(() => _deletingAccount = true);
    try {
      await repository.deleteAccount();
    } catch (error) {
      _setNotice(
        friendlyAuthError(
          error,
          fallback: 'PAXI could not delete this account.',
        ),
        error: true,
      );
    } finally {
      if (mounted) setState(() => _deletingAccount = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final client = ref.watch(supabaseClientProvider);
    final profileAsync = ref.watch(paxiProfileProvider);
    ref.listen(paxiProfileProvider, (previous, next) {
      next.whenData((profile) {
        if (profile != null && mounted) setState(() => _applyProfile(profile));
      });
    });
    final email = client?.auth.currentUser?.email ?? 'Signed-in account';

    return Scaffold(
      appBar: AppBar(title: const Text('My Account')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
        children: [
          PaxiSurface(
            child: Row(
              children: [
                Container(
                  height: 54,
                  width: 54,
                  decoration: BoxDecoration(
                    color: PaxiColors.gold.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    color: PaxiColors.goldOnDark,
                    size: 29,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        email,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 7),
                      const PaxiStatusChip(
                        label: 'Email account',
                        icon: Icons.verified_user_outlined,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_notice != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (_noticeIsError ? PaxiColors.error : PaxiColors.success)
                    .withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _notice!,
                style: TextStyle(
                  color: _noticeIsError ? PaxiColors.error : PaxiColors.success,
                ),
              ),
            ),
          ],
          const SizedBox(height: 22),
          Text(
            'Profile details',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          profileAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, stack) => PaxiSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Profile could not be loaded',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your signed-in session is still available. Retry loading your profile.',
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => ref.invalidate(paxiProfileProvider),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
            data: (profile) {
              if (profile == null) return const SizedBox.shrink();
              _applyProfile(profile);
              return PaxiSurface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label('Display name'),
                    TextField(
                      controller: _displayNameController,
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 14),
                    _label('Phone number (optional)'),
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(hintText: '+234...'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'A phone number saved here is not marked as verified. Phone verification is a separate feature.',
                      style: TextStyle(
                        color: PaxiColors.textTertiary,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _savingProfile ? null : _saveProfile,
                      icon: _savingProfile
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined),
                      label: const Text('Save profile'),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Account role: ${profile.role}',
                      style: const TextStyle(
                        color: PaxiColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    if (profile.role == 'admin') ...[
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () {
                          final client = ref.read(supabaseClientProvider);
                          if (client == null) return;
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AdminAiAssistantPage(client: client),
                            ),
                          );
                        },
                        icon: const Icon(Icons.auto_awesome_rounded),
                        label: const Text('Open PAXI AI assistant'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () {
                          final client = ref.read(supabaseClientProvider);
                          if (client == null) return;
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ContentRightsPage(client: client),
                            ),
                          );
                        },
                        icon: const Icon(Icons.policy_outlined),
                        label: const Text('Manage content rights'),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          Text(
            'Account security',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          PaxiSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.phonelink_lock_outlined,
                      color: PaxiColors.goldOnDark,
                    ),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Trusted device protection',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                const Text(
                  'PAXI remembers this installation after a successful email verification. A new phone or reinstall may require another code.',
                  style: TextStyle(
                    color: PaxiColors.textSecondary,
                    height: 1.45,
                    fontSize: 12,
                  ),
                ),
                const Divider(height: 26),
                _label('Current password'),
                TextField(
                  controller: _currentPasswordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    hintText: 'Current password',
                  ),
                ),
                const SizedBox(height: 12),
                _label('New password'),
                TextField(
                  controller: _newPasswordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    hintText: 'At least 8 characters',
                  ),
                ),
                const SizedBox(height: 12),
                _label('Confirm new password'),
                TextField(
                  controller: _confirmPasswordController,
                  obscureText: true,
                  decoration: const InputDecoration(hintText: 'Enter it again'),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _changingPassword ? null : _changePassword,
                  icon: _changingPassword
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.lock_reset_outlined),
                  label: const Text('Change password'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _deletingAccount ? null : _signOut,
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Sign out of this device'),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: _deletingAccount ? null : _deleteAccount,
            icon: const Icon(Icons.delete_outline, color: PaxiColors.error),
            label: Text(
              _deletingAccount
                  ? 'Deleting account…'
                  : 'Delete account permanently',
              style: const TextStyle(color: PaxiColors.error),
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
    ),
  );
}
