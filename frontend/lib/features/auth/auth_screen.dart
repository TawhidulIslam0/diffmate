// ignore_for_file: curly_braces_in_flow_control_structures

import 'package:flutter/material.dart';
import '../../core/services/auth_service.dart';

class AuthScreen extends StatefulWidget { const AuthScreen({super.key}); @override State<AuthScreen> createState() => _AuthScreenState(); }
class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController(); final _password = TextEditingController(); final _auth = AuthService();
  bool _register = false; bool _loading = false;
  @override void dispose() { _email.dispose(); _password.dispose(); super.dispose(); }
  Future<void> _submit() async {
    if (_email.text.trim().isEmpty || _password.text.length < 8) { _message('Enter an email and password of at least 8 characters.'); return; }
    setState(() => _loading = true);
    try { if (_register) await _auth.signUp(_email.text.trim(), _password.text); else await _auth.signIn(_email.text.trim(), _password.text); if (mounted) Navigator.pop(context, true); }
    catch (error) { _message(error.toString()); } finally { if (mounted) setState(() => _loading = false); }
  }
  void _message(String value) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(_register ? 'Create account' : 'Sign in')), body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const Icon(Icons.compare_arrows, size: 52), const SizedBox(height: 16), Text(_register ? 'Create your DiffMate account' : 'Welcome back', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall), const SizedBox(height: 22),
    TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())), const SizedBox(height: 12),
    TextField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'Password (8+ characters)', border: OutlineInputBorder())), const SizedBox(height: 16),
    FilledButton(onPressed: _loading ? null : _submit, child: _loading ? const CircularProgressIndicator() : Text(_register ? 'Create account' : 'Sign in')),
    TextButton(onPressed: () => setState(() => _register = !_register), child: Text(_register ? 'Already registered? Sign in' : 'New here? Create an account')),
  ])))));
}
