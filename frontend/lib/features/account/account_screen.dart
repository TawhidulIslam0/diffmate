import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../../core/config/app_config.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/billing_service.dart';
import '../auth/auth_screen.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _auth = AuthService();
  final _billing = BillingService();
  bool _signedIn = false;
  String _email = '';

  @override
  void initState() {
    super.initState();
    _restore();
    _billing.listen((purchase) {
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        /* server verification required before granting Pro */
      }
    });
  }

  Future<void> _restore() async {
    final token = await _auth.restoreToken();
    if (mounted) {
      setState(() => _signedIn = token != null);
    }
  }

  @override
  void dispose() {
    _billing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Account')),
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
                      'Text comparisons · Local history · Import · Export',
                    ),
                    const Divider(height: 24),
                    const Text(
                      'PRO',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Text(
                      'Planned advanced documents, images, spreadsheets, cloud sync and AI tools',
                    ),
                    const SizedBox(height: 12),
                    // ignore: prefer_const_constructors
                    Text(
                      AppConfig.proMonthlyPriceLabel,
                      style: const TextStyle(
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
                leading: Icon(
                  _signedIn ? Icons.verified_user : Icons.account_circle_outlined,
                ),
                title: Text(_signedIn ? 'Signed in' : 'Email account'),
                subtitle: Text(
                  _signedIn ? _email : 'Sign in to enable account features',
                ),
                trailing: TextButton(
                  onPressed: _signedIn ? _logout : _openAuth,
                  child: Text(_signedIn ? 'Sign out' : 'Sign in'),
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
    } catch (e) {
      if (mounted) _show('Billing error: $e');
    }
  }

  void _show(String message) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _openAuth() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
    if (result == true && mounted) {
      setState(() {
        _signedIn = true;
        _email = '';
      });
    }
  }

  Future<void> _logout() async {
    await _auth.signOut();
    if (mounted) setState(() => _signedIn = false);
  }
}