import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../../core/config/app_config.dart';
import '../../core/services/billing_service.dart';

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

  @override
  void initState() {
    super.initState();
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
    super.dispose();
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
                      'Text, PDF and Word text comparisons · Local history · Import · Export',
                    ),
                    const Divider(height: 24),
                    const Text(
                      'PRO',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Text(
                      'Planned Excel/image comparisons, PDF OCR, cloud sync and AI tools',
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
                'Text comparisons run locally on this device. Cloud features are optional.',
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
