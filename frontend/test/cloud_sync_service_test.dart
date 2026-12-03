import 'dart:convert';

import 'package:diffmate/core/models/comparison_record.dart';
import 'package:diffmate/core/services/cloud_sync_service.dart';
import 'package:diffmate/core/services/cloud_sync_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test(
    'uploads once when opted in and keeps the local record linked',
    () async {
      final preferences =
          _FakePreferences()
            ..values['account_email'] = 'user@example.com'
            ..values['access_token'] = 'valid-token'
            ..values['cloud_sync_enabled:user@example.com'] = 'true';
      final local = _FakeSyncStore([
        ComparisonRecord(
          clientId: 'local-1',
          title: 'Local comparison',
          originalText: 'before',
          revisedText: 'after',
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      ]);
      final api = _FakeSyncApi();
      final service = CloudSyncService(
        client: api,
        preferences: preferences,
        store: local,
      );

      final firstSync = await service.syncIfEnabled();
      final secondSync = await service.syncIfEnabled();

      expect(firstSync?.uploaded, 1);
      expect(secondSync?.uploaded, 0);
      expect(api.uploadCount, 1);
      expect(local.records.single.cloudUserId, 'user-1');
      service.dispose();
    },
  );

  test('downloads remote comparisons into local history', () async {
    final preferences = _enabledPreferences();
    final local = _FakeSyncStore([]);
    final api =
        _FakeSyncApi()
          ..remoteRecords.add(
            _remote(
              clientId: 'remote-1',
              createdAt: '2026-12-01T10:00:00.000Z',
            ),
          );
    final service = CloudSyncService(
      client: api,
      preferences: preferences,
      store: local,
    );

    final result = await service.syncIfEnabled();

    expect(result?.downloaded, 1);
    expect(local.records.single.clientId, 'remote-1');
    expect(local.records.single.cloudUserId, 'user-1');
    service.dispose();
  });

  test('propagates local deletions to the cloud tombstone', () async {
    final preferences = _enabledPreferences();
    final local = _FakeSyncStore([
      ComparisonRecord(
        clientId: 'deleted-1',
        title: 'Deleted comparison',
        originalText: 'before',
        revisedText: 'after',
        createdAt: DateTime.utc(2026, 12, 1),
        cloudUserId: 'user-1',
        isDeleted: true,
      ),
    ]);
    final api =
        _FakeSyncApi()
          ..remoteRecords.add(
            _remote(
              clientId: 'deleted-1',
              createdAt: '2026-12-01T10:00:00.000Z',
            ),
          );
    final service = CloudSyncService(
      client: api,
      preferences: preferences,
      store: local,
    );

    final result = await service.syncIfEnabled();

    expect(result?.deleted, 1);
    expect(api.remoteRecords.single['deletedAt'], isNotNull);
    service.dispose();
  });

  test('does not upload unless the server confirms the Pro plan', () async {
    final preferences = _enabledPreferences();
    final local = _FakeSyncStore([
      ComparisonRecord(
        clientId: 'local-1',
        title: 'Local comparison',
        originalText: 'before',
        revisedText: 'after',
        createdAt: DateTime.utc(2026, 12, 1),
      ),
    ]);
    final api = _FakeSyncApi(plan: 'FREE');
    final service = CloudSyncService(
      client: api,
      preferences: preferences,
      store: local,
    );

    await expectLater(
      service.syncIfEnabled(),
      throwsA(isA<CloudSyncException>()),
    );

    expect(api.uploadCount, 0);
    expect(local.records.single.cloudUserId, isNull);
    service.dispose();
  });

  test('does not transfer records already linked to another account', () async {
    final preferences = _enabledPreferences();
    final local = _FakeSyncStore([
      ComparisonRecord(
        clientId: 'other-account-record',
        title: 'Private to another account',
        originalText: 'before',
        revisedText: 'after',
        createdAt: DateTime.utc(2026, 12, 1),
        cloudUserId: 'another-user',
      ),
    ]);
    final api = _FakeSyncApi();
    final service = CloudSyncService(
      client: api,
      preferences: preferences,
      store: local,
    );

    final result = await service.syncIfEnabled();

    expect(result?.uploaded, 0);
    expect(api.uploadCount, 0);
    expect(local.records.single.cloudUserId, 'another-user');
    service.dispose();
  });
}

_FakePreferences _enabledPreferences() =>
    _FakePreferences()
      ..values['account_email'] = 'user@example.com'
      ..values['access_token'] = 'valid-token'
      ..values['cloud_sync_enabled:user@example.com'] = 'true';

Map<String, dynamic> _remote({
  required String clientId,
  required String createdAt,
}) => {
  'clientId': clientId,
  'title': 'Remote comparison',
  'originalText': 'before',
  'revisedText': 'after',
  'createdAt': createdAt,
  'deletedAt': null,
};

class _FakePreferences implements CloudSyncPreferences {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class _FakeSyncStore implements CloudSyncStore {
  _FakeSyncStore(this.records);

  final List<ComparisonRecord> records;

  @override
  Future<List<ComparisonRecord>> allForSync(String userId) async =>
      records
          .where(
            (record) =>
                record.cloudUserId == null || record.cloudUserId == userId,
          )
          .toList();

  @override
  Future<void> markSynced(String clientId, String userId) async {
    final index = records.indexWhere((record) => record.clientId == clientId);
    if (index >= 0) {
      records[index] = _copy(records[index], cloudUserId: userId);
    }
  }

  @override
  Future<void> markDeleted(String clientId, String userId) async {
    final index = records.indexWhere((record) => record.clientId == clientId);
    if (index >= 0) {
      records[index] = _copy(
        records[index],
        cloudUserId: userId,
        isDeleted: true,
      );
    }
  }

  @override
  Future<void> removeByClientId(String clientId, String userId) async {
    records.removeWhere((record) => record.clientId == clientId);
  }

  @override
  Future<void> saveCloudRecord(ComparisonRecord record, String userId) async {
    final index = records.indexWhere(
      (candidate) => candidate.clientId == record.clientId,
    );
    final linked = _copy(record, cloudUserId: userId);
    if (index < 0) {
      records.add(linked);
    } else {
      records[index] = linked;
    }
  }

  ComparisonRecord _copy(
    ComparisonRecord record, {
    String? cloudUserId,
    bool? isDeleted,
  }) => ComparisonRecord(
    id: record.id,
    clientId: record.clientId,
    title: record.title,
    originalText: record.originalText,
    revisedText: record.revisedText,
    createdAt: record.createdAt,
    cloudUserId: cloudUserId ?? record.cloudUserId,
    isDeleted: isDeleted ?? record.isDeleted,
  );
}

class _FakeSyncApi extends http.BaseClient {
  _FakeSyncApi({this.plan = 'PRO'});

  final String plan;
  final List<Map<String, dynamic>> remoteRecords = [];
  int uploadCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    if (path == '/api/account') {
      return _jsonResponse(request, {
        'user': {'id': 'user-1', 'plan': plan},
      });
    }
    if (path == '/api/comparisons' && request.method == 'GET') {
      return _jsonResponse(request, {
        'comparisons': remoteRecords,
        'nextCursor': null,
      });
    }
    if (path == '/api/comparisons' && request.method == 'POST') {
      uploadCount++;
      final body =
          jsonDecode((request as http.Request).body) as Map<String, dynamic>;
      final existing = remoteRecords.where(
        (record) => record['clientId'] == body['clientId'],
      );
      final record =
          existing.isEmpty
              ? {...body, 'createdAt': body['createdAt'], 'deletedAt': null}
              : existing.first;
      if (existing.isEmpty) remoteRecords.add(record);
      return _jsonResponse(request, {'comparison': record});
    }
    if (path.startsWith('/api/comparisons/client/') &&
        request.method == 'DELETE') {
      final clientId = path.split('/').last;
      final record = remoteRecords.firstWhere(
        (value) => value['clientId'] == clientId,
      );
      record['deletedAt'] = DateTime.utc(2026, 12, 3).toIso8601String();
      return http.StreamedResponse(const Stream.empty(), 204);
    }
    return _jsonResponse(request, {
      'message': 'Unexpected test request: ${request.method} $path',
    }, statusCode: 404);
  }

  http.StreamedResponse _jsonResponse(
    http.BaseRequest request,
    Map<String, Object?> body, {
    int statusCode = 200,
  }) => http.StreamedResponse(
    Stream.value(utf8.encode(jsonEncode(body))),
    statusCode,
    request: request,
    headers: const {'content-type': 'application/json'},
  );
}
