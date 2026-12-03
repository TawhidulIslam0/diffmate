import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/diff_line.dart';

class AiChangeExplanation {
  const AiChangeExplanation({
    required this.summary,
    required this.details,
    required this.omittedChangeCount,
  });

  final String summary;
  final List<String> details;
  final int omittedChangeCount;
}

abstract interface class AiExplanationTokenStorage {
  Future<String?> readAccessToken();
}

class SecureAiExplanationTokenStorage implements AiExplanationTokenStorage {
  SecureAiExplanationTokenStorage(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readAccessToken() => _storage.read(key: 'access_token');
}

class AiChangeExplanationException implements Exception {
  const AiChangeExplanationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AiChangeExplanationService {
  AiChangeExplanationService({
    http.Client? client,
    AiExplanationTokenStorage? tokenStorage,
    FlutterSecureStorage? secureStorage,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _tokenStorage =
           tokenStorage ??
           SecureAiExplanationTokenStorage(
             secureStorage ?? const FlutterSecureStorage(),
           );

  static const _maxChanges = 20;
  static const _maxExcerptRunes = 400;

  final http.Client _client;
  final bool _ownsClient;
  final AiExplanationTokenStorage _tokenStorage;

  void dispose() {
    if (_ownsClient) _client.close();
  }

  Future<AiChangeExplanation> explain(List<DiffLine> lines) async {
    final request = _collectChanges(lines);
    if (request.changes.isEmpty) {
      return const AiChangeExplanation(
        summary: 'No differences were detected with the current settings.',
        details: [],
        omittedChangeCount: 0,
      );
    }

    final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/explanations');
    if (!kDebugMode && uri.scheme != 'https') {
      throw const AiChangeExplanationException(
        'AI explanations require an HTTPS API endpoint in release builds.',
      );
    }
    final token = await _tokenStorage.readAccessToken();
    if (token == null || token.isEmpty) {
      throw const AiChangeExplanationException(
        'Sign in again before requesting an AI explanation.',
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(request.toJson()),
          )
          .timeout(const Duration(seconds: 35));
    } on TimeoutException {
      throw const AiChangeExplanationException(
        'The AI explanation request timed out. Try again.',
      );
    }
    if (response.statusCode >= 400) {
      var message = 'AI explanation failed (HTTP ${response.statusCode}).';
      try {
        dynamic payload;
        try {
          payload = jsonDecode(response.body);
        } on FormatException {
          throw const AiChangeExplanationException(
            'The server returned invalid JSON for the AI explanation.',
          );
        }
        if (payload is Map<String, dynamic> && payload['message'] is String) {
          message = payload['message'] as String;
        }
      } on FormatException {
        // Keep the status-based message for non-JSON API responses.
      }
      throw AiChangeExplanationException(message);
    }

    final payload = jsonDecode(response.body);
    if (payload is! Map<String, dynamic> ||
        payload['summary'] is! String ||
        payload['details'] is! List ||
        (payload['details'] as List).any((detail) => detail is! String)) {
      throw const AiChangeExplanationException(
        'The server returned an invalid AI explanation.',
      );
    }
    return AiChangeExplanation(
      summary: payload['summary'] as String,
      details: (payload['details'] as List).cast<String>(),
      omittedChangeCount: request.omittedChangeCount,
    );
  }

  _ChangeRequest _collectChanges(List<DiffLine> lines) {
    final changes = <Map<String, Object?>>[];
    var index = 0;
    while (index < lines.length) {
      if (lines[index].kind == DiffKind.unchanged) {
        index++;
        continue;
      }

      final removed = <DiffLine>[];
      final added = <DiffLine>[];
      final modified = <DiffLine>[];
      while (index < lines.length && lines[index].kind != DiffKind.unchanged) {
        final line = lines[index];
        switch (line.kind) {
          case DiffKind.removed:
            removed.add(line);
          case DiffKind.added:
            added.add(line);
          case DiffKind.modified:
            modified.add(line);
          case DiffKind.unchanged:
            break;
        }
        index++;
      }

      final pairedCount =
          removed.length < added.length ? removed.length : added.length;
      for (var pair = 0; pair < pairedCount; pair++) {
        changes.add({
          'type': 'replacement',
          'original': _excerpt(removed[pair].text),
          'revised': _excerpt(added[pair].text),
        });
      }
      for (var item = pairedCount; item < added.length; item++) {
        changes.add({
          'type': 'addition',
          'revised': _excerpt(added[item].text),
        });
      }
      for (var item = pairedCount; item < removed.length; item++) {
        changes.add({
          'type': 'removal',
          'original': _excerpt(removed[item].text),
        });
      }
      for (final line in modified) {
        changes.add({'type': 'modified', 'text': _excerpt(line.text)});
      }
    }

    final omittedChangeCount =
        changes.length > _maxChanges ? changes.length - _maxChanges : 0;
    return _ChangeRequest(
      changes: changes.take(_maxChanges).toList(),
      omittedChangeCount: omittedChangeCount,
    );
  }

  String _excerpt(String value) {
    final runes = value.runes.toList();
    if (runes.length <= _maxExcerptRunes) return value;
    return '${String.fromCharCodes(runes.take(_maxExcerptRunes - 3))}...';
  }
}

class _ChangeRequest {
  const _ChangeRequest({
    required this.changes,
    required this.omittedChangeCount,
  });

  final List<Map<String, Object?>> changes;
  final int omittedChangeCount;

  Map<String, Object?> toJson() => {
    'changes': changes,
    'omittedChangeCount': omittedChangeCount,
  };
}
