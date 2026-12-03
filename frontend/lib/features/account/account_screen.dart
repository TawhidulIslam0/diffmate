import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../../core/config/app_config.dart';
import '../../core/services/billing_service.dart';
import '../../core/services/cloud_sync_service.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.email,
    required this.onSignOut,
  });

  final String email;
  final Future<void> Function() onSignOut;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _billing = BillingService();
  final _cloudSync = CloudSyncService();
  CloudAccount? _cloudAccount;
  bool _syncEnabled = false;
  bool _syncStatusLoading = true;
  bool _syncing = false;
  String? _syncStatusError;

  @override
  void initState() {
    super.initState();
    _loadCloudSyncStatus();
    _billing.listen((purchase) {
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        /* server verification required before granting Pro */
      }
    });
  }

  @override
  void dispose() {
    _billing.dispose();
    _cloudSync.dispose();
    super.dispose();
  }

  Future<void> _loadCloudSyncStatus() async {
    try {
      final account = await _cloudSync.getAccount();
      final enabled = await _cloudSync.isEnabledFor(widget.email);
      if (!mounted) return;
      setState(() {
        _cloudAccount = account;
        _syncEnabled = enabled;
        _syncStatusLoading = false;
        _syncStatusError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _syncStatusError = error.toString();
        _syncStatusLoading = false;
      });
    }
  }

  Future<void> _setCloudSyncEnabled(bool enabled) async {
    final account = _cloudAccount;
    if (account == null) return;
    if (enabled && !account.isPro) {
      _show('Cloud sync requires an active Pro plan verified by the server.');
      return;
    }

    if (enabled) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Enable cloud sync?'),
          content: const Text(
            'Your saved comparisons, including their text, will be sent '
            'to DiffMate and synced to devices using this account. Turning '
            'sync off stops future syncing but does not erase cloud copies. '
            'Delete synced comparisons while sync is on to remove them from '
            'your other devices too.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Enable sync'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    try {
      await _cloudSync.setEnabledFor(widget.email, enabled);
      if (!mounted) return;
      setState(() {
        _syncEnabled = enabled;
        _syncing = enabled;
      });
      if (enabled) {
        final result = await _cloudSync.syncNow();
        if (mounted) _showSyncResult(result);
      }
    } catch (error) {
      if (mounted) {
        _show(
          enabled
              ? 'Sync is enabled, but your local history was not fully synced: $error'
              : 'Could not turn off cloud sync: $error',
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _showSyncResult(CloudSyncResult result) {
    _show(
      'Sync complete: ${result.uploaded} uploaded, '
      '${result.downloaded} downloaded, ${result.deleted} deletions synced.',
    );
  }

  Widget _cloudSyncCard() {
    final account = _cloudAccount;
    final subtitle = _syncStatusLoading
        ? 'Checking your Pro status...'
        : _syncStatusError != null
            ? 'Could not check Pro status: $_syncStatusError'
            : account?.isPro == true
                ? 'Your comparisons sync to your account when enabled.'
                : 'Pro feature. The server must verify your subscription.';

    return Card(
      child: Column(
        children: [
          SwitchListTile.adaptive(
            secondary: _syncing
                ? const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_sync_outlined),
            title: const Text('Cloud synchronization'),
            subtitle: Text(subtitle),
            value: _syncEnabled,
            onChanged: _syncStatusLoading ||
                    _syncing ||
                    account == null ||
                    (!account.isPro && !_syncEnabled)
                ? null
                : (enabled) => _setCloudSyncEnabled(enabled),
          ),
          if (_syncStatusError != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _loadCloudSyncStatus,
                child: const Text('Retry'),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DiffMate Pro',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Free core comparisons. Pro adds advanced tools as they become available.',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'FREE',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Text(
                      'Text, PDF, Word, Excel, image and OCR comparisons · Local history · Import · Export',
                    ),
                    const Divider(height: 24),
                    const Text(
                      'PRO',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Text(
                      'Cloud sync with verified Pro status · AI tools planned',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      AppConfig.proMonthlyPriceLabel,
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Text(
                      'Product ID: diffmate_pro_monthly',
                      style: TextStyle(fontSize: 11),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _buy,
                        child: const Text(r'Subscribe — $10/month'),
                      ),
                    ),
                    TextButton(
                      onPressed: _billing.restore,
                      child: const Text('Restore purchases'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            _cloudSyncCard(),
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: const Text('Profile'),
                subtitle: Text(widget.email),
                trailing: TextButton(
                  onPressed: _signOut,
                  child: const Text('Sign out'),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const ListTile(
              title: Text('Privacy'),
              subtitle: Text(
                'Comparisons stay on this device unless you enable cloud sync. '
                'Cloud sync sends comparison text to the DiffMate server.',
              ),
            ),
          ],
        ),
      );

  Future<void> _buy() async {
    try {
      final product = await _billing.loadProProduct();
      if (product == null) {
        if (mounted) {
          _show('Product not found. Configure it in Play Console first.');
        }
        return;
      }
      await _billing.buy(product);
    } catch (error) {
      if (mounted) _show('Billing error: $error');
    }
  }

  Future<void> _signOut() async {
    try {
      await widget.onSignOut();
    } catch (error) {
      if (mounted) _show('Could not sign out: $error');
    }
  }

  void _show(String message) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
}
