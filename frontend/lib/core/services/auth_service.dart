import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';

class AuthService {
  AuthService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  static const _storage = FlutterSecureStorage();
  String? _token;
  String? get token => _token;

  Future<void> _storeSession(Map<String, dynamic> payload, String email) async {
    final token = payload['token'] as String?;
    if (token == null || token.isEmpty) {
      throw StateError('The authentication response did not include a token.');
    }
    _token = token;
    await _storage.write(key: 'access_token', value: token);
    await _storage.write(key: 'account_email', value: email);
  }

  Future<Map<String, dynamic>> _request(
      String path, Map<String, String> body) async {
    final response = await _client.post(
        Uri.parse('${AppConfig.apiBaseUrl}$path'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body));
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw Exception(payload['message'] ?? 'Request failed');
    }
    return payload;
  }

  Future<void> signUp(String email, String password) async {
    final payload = await _request(
        '/api/auth/register', {'email': email, 'password': password});
    await _storeSession(payload, email);
  }

  Future<void> signIn(String email, String password) async {
    final payload = await _request(
        '/api/auth/login', {'email': email, 'password': password});
    await _storeSession(payload, email);
  }

  Future<void> signOut() async {
    _token = null;
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'account_email');
  }

  Future<String?> restoreToken() async {
    _token = await _storage.read(key: 'access_token');
    return _token;
  }

  Future<String?> restoreEmail() => _storage.read(key: 'account_email');
}
