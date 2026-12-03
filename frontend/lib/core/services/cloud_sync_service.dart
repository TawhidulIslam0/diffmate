import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/comparison_record.dart';
import 'cloud_sync_store.dart';
import 'local_database.dart';

class CloudSyncException implements Exception {
  const CloudSyncException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CloudAccount {
  const CloudAccount({required this.id, required this.plan});

  final String id;
  final String plan;

  bool get isPro => plan == 'PRO';
}

class CloudSyncResult {
  const CloudSyncResult({
    required this.uploaded,
    required this.downloaded,
    required this.deleted,
  });

  final int uploaded;
  final int downloaded;
  final int deleted;
}

abstract interface class CloudSyncPreferences {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

class SecureCloudSyncPreferences implements CloudSyncPreferences {
  SecureCloudSyncPreferences(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class CloudSyncService {
  CloudSyncService({
    http.Client? client,
    FlutterSecureStorage? secureStorage,
    CloudSyncPreferences? preferences,
    CloudSyncStore? store,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _preferences =
           preferences ??
           SecureCloudSyncPreferences(
             secureStorage ?? const FlutterSecureStorage(),
           ),
       _store = store ?? LocalDatabase.instance;

  final http.Client _client;
  final bool _ownsClient;
  final CloudSyncPreferences _preferences;
  final CloudSyncStore _store;

  void dispose() {
    if (_ownsClient) _client.close();
  }

  Future<CloudAccount> getAccount() async {
    final payload = await _request('GET', '/api/account');
    final user = payload['user'];
    if (user is! Map<String, dynamic> ||
        user['id'] is! String ||
        user['plan'] is! String) {
      throw const CloudSyncException(
        'The account response is missing sync entitlement details.',
      );
    }
    return CloudAccount(id: user['id'] as String, plan: user['plan'] as String);
  }

  Future<bool> isEnabledFor(String accountEmail) async {
    return await _preferences.read(_preferenceKey(accountEmail)) == 'true';
  }

  Future<void> setEnabledFor(String accountEmail, bool enabled) async {
    final key = _preferenceKey(accountEmail);
    if (enabled) {
      await _preferences.write(key, 'true');
    } else {
      await _preferences.delete(key);
    }
  }

  Future<CloudSyncResult?> syncIfEnabled() async {
    final email = await _preferences.read('account_email');
    if (email == null || !await isEnabledFor(email)) return null;
    final account = await getAccount();
    return _sync(account);
  }

  Future<CloudSyncResult> syncNow() async {
    final account = await getAccount();
    final email = await _preferences.read('account_email');
    if (email == null || !await isEnabledFor(email)) {
      throw const CloudSyncException(
        'Enable cloud sync in Profile before syncing comparisons.',
      );
    }
    return _sync(account);
  }

  Future<CloudSyncResult> _sync(CloudAccount account) async {
    if (!account.isPro) {
      throw const CloudSyncException('Cloud sync requires an active Pro plan.');
    }

    final remote = await _loadRemoteComparisons();
    final remoteByClientId = {
      for (final record in remote) record.clientId: record,
    };
    final local = await _store.allForSync(account.id);
    final localClientIds = local.map((record) => record.clientId).toSet();
    var uploaded = 0;
    var downloaded = 0;
    var deleted = 0;

    for (final record in local) {
      final cloudRecord = remoteByClientId[record.clientId];
      if (record.isDeleted) {
        if (record.cloudUserId == account.id &&
            cloudRecord != null &&
            cloudRecord.deletedAt == null) {
          await _request(
            'DELETE',
            '/api/comparisons/client/${Uri.encodeComponent(record.clientId)}',
            expectEmpty: true,
          );
          deleted++;
        } else {
          await _store.removeByClientId(record.clientId, account.id);
        }
        continue;
      }

      if (cloudRecord?.deletedAt != null) {
        await _store.markDeleted(record.clientId, account.id);
        deleted++;
        continue;
      }
      if (record.cloudUserId == account.id && cloudRecord != null) continue;

      final response = await _request(
        'POST',
        '/api/comparisons',
        body: {
          'clientId': record.clientId,
          'title': record.title,
          'originalText': record.originalText,
          'revisedText': record.revisedText,
          'createdAt': record.createdAt.toUtc().toIso8601String(),
        },
      );
      final raw = response['comparison'];
      if (raw is! Map<String, dynamic>) {
        throw const CloudSyncException(
          'The server did not return the saved comparison.',
        );
      }
      final saved = _recordFromJson(raw);
      if (saved.deletedAt != null) {
        await _store.markDeleted(record.clientId, account.id);
        deleted++;
      } else {
        await _store.markSynced(record.clientId, account.id);
        remoteByClientId[record.clientId] = saved;
        uploaded++;
      }
    }

    for (final record in remote) {
      if (record.deletedAt != null ||
          localClientIds.contains(record.clientId)) {
        continue;
      }
      await _store.saveCloudRecord(record.toComparisonRecord(), account.id);
      downloaded++;
    }

    return CloudSyncResult(
      uploaded: uploaded,
      downloaded: downloaded,
      deleted: deleted,
    );
  }

  Future<List<_RemoteComparison>> _loadRemoteComparisons() async {
    final records = <_RemoteComparison>[];
    String? cursor;
    do {
      final uri = Uri.parse(
        '${AppConfig.apiBaseUrl}/api/comparisons',
      ).replace(queryParameters: cursor == null ? null : {'cursor': cursor});
      final payload = await _requestUri('GET', uri);
      final batch = payload['comparisons'];
      if (batch is! List) {
        throw const CloudSyncException(
          'The server returned an invalid comparison history.',
        );
      }
      records.addAll(
        batch.map((value) {
          if (value is! Map<String, dynamic>) {
            throw const CloudSyncException(
              'The server returned an invalid comparison record.',
            );
          }
          return _recordFromJson(value);
        }),
      );
      final nextCursor = payload['nextCursor'];
      if (nextCursor != null && nextCursor is! String) {
        throw const CloudSyncException(
          'The server returned an invalid history cursor.',
        );
      }
      if (nextCursor == cursor && nextCursor != null) {
        throw const CloudSyncException(
          'The server repeated a history cursor during synchronization.',
        );
      }
      cursor = nextCursor as String?;
    } while (cursor != null);
    return records;
  }

  _RemoteComparison _recordFromJson(Map<String, dynamic> value) {
    try {
      return _RemoteComparison(
        clientId: value['clientId'] as String,
        title: value['title'] as String,
        originalText: value['originalText'] as String,
        revisedText: value['revisedText'] as String,
        createdAt: DateTime.parse(value['createdAt'] as String),
        deletedAt:
            value['deletedAt'] == null
                ? null
                : DateTime.parse(value['deletedAt'] as String),
      );
    } on Object catch (error) {
      throw CloudSyncException(
        'The server returned an invalid comparison: $error',
      );
    }
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, Object?>? body,
    bool expectEmpty = false,
  }) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}$path');
    return _requestUri(method, uri, body: body, expectEmpty: expectEmpty);
  }

  Future<Map<String, dynamic>> _requestUri(
    String method,
    Uri uri, {
    Map<String, Object?>? body,
    bool expectEmpty = false,
  }) async {
    if (!kDebugMode && uri.scheme != 'https') {
      throw const CloudSyncException(
        'Cloud sync requires an HTTPS API endpoint in release builds.',
      );
    }
    final token = await _preferences.read('access_token');
    if (token == null || token.isEmpty) {
      throw const CloudSyncException('Sign in again before using cloud sync.');
    }

    final headers = {
      'Authorization': 'Bearer $token',
      if (body != null) 'Content-Type': 'application/json',
    };
    final response = switch (method) {
      'GET' => await _client.get(uri, headers: headers),
      'POST' => await _client.post(
        uri,
        headers: headers,
        body: jsonEncode(body),
      ),
      'DELETE' => await _client.delete(uri, headers: headers),
      _ => throw ArgumentError.value(method, 'method', 'Unsupported method'),
    };
    if (response.statusCode >= 400) {
      String message = 'Cloud sync failed (HTTP ${response.statusCode}).';
      try {
        final payload = jsonDecode(response.body);
        if (payload is Map<String, dynamic> && payload['message'] is String) {
          message = payload['message'] as String;
        }
      } on FormatException {
        // Keep the status-based message for non-JSON API responses.
      }
      throw CloudSyncException(message);
    }
    if (expectEmpty && response.statusCode == 204) {
      return const {};
    }
    try {
      final payload = jsonDecode(response.body);
      if (payload is Map<String, dynamic>) return payload;
    } on FormatException {
      throw const CloudSyncException('The server returned invalid JSON.');
    }
    throw const CloudSyncException('The server returned an invalid response.');
  }

  String _preferenceKey(String accountEmail) =>
      'cloud_sync_enabled:${accountEmail.toLowerCase()}';
}

class _RemoteComparison {
  const _RemoteComparison({
    required this.clientId,
    required this.title,
    required this.originalText,
    required this.revisedText,
    required this.createdAt,
    required this.deletedAt,
  });

  final String clientId;
  final String title;
  final String originalText;
  final String revisedText;
  final DateTime createdAt;
  final DateTime? deletedAt;

  ComparisonRecord toComparisonRecord() => ComparisonRecord(
    clientId: clientId,
    title: title,
    originalText: originalText,
    revisedText: revisedText,
    createdAt: createdAt,
  );
}
