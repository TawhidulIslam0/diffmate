import 'dart:convert';

import 'package:diffmate/core/models/diff_line.dart';
import 'package:diffmate/core/services/ai_change_explanation_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TokenStorage implements AiExplanationTokenStorage {
  int reads = 0;

  @override
  Future<String?> readAccessToken() async {
    reads++;
    return 'test-access-token';
  }
}

void main() {
  test('sends bounded changed excerpts but excludes unchanged text', () async {
    late Map<String, dynamic> sent;
    final client = MockClient((request) async {
      sent = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'summary': 'A value was replaced.',
          'details': ['The old value changed to the new value.'],
        }),
        200,
      );
    });
    final service = AiChangeExplanationService(
      client: client,
      tokenStorage: _TokenStorage(),
    );
    final longText = 'a' * 450;

    final explanation = await service.explain([
      const DiffLine(kind: DiffKind.unchanged, text: 'unchanged secret'),
      DiffLine(kind: DiffKind.removed, text: longText),
      const DiffLine(kind: DiffKind.added, text: 'new value'),
      const DiffLine(kind: DiffKind.unchanged, text: 'also private'),
    ]);

    expect(explanation.summary, 'A value was replaced.');
    expect(sent['changes'], hasLength(1));
    expect(sent['changes'][0]['type'], 'replacement');
    expect(sent['changes'][0]['original'], '${'a' * 397}...');
    expect(sent['changes'][0]['revised'], 'new value');
    expect(jsonEncode(sent), isNot(contains('unchanged secret')));
    expect(jsonEncode(sent), isNot(contains('also private')));
    service.dispose();
  });

  test(
    'sends at most twenty change groups and reports the omitted count',
    () async {
      late Map<String, dynamic> sent;
      final client = MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'summary': 'Many changes.', 'details': <String>[]}),
          200,
        );
      });
      final service = AiChangeExplanationService(
        client: client,
        tokenStorage: _TokenStorage(),
      );
      final lines = <DiffLine>[];
      for (var index = 0; index < 21; index++) {
        lines.add(DiffLine(kind: DiffKind.removed, text: 'removed $index'));
        lines.add(const DiffLine(kind: DiffKind.unchanged, text: 'separator'));
      }

      final explanation = await service.explain(lines);

      expect(sent['changes'], hasLength(20));
      expect(sent['omittedChangeCount'], 1);
      expect(explanation.omittedChangeCount, 1);
      service.dispose();
    },
  );

  test(
    'returns a local no-difference result without reading a token',
    () async {
      var requests = 0;
      final storage = _TokenStorage();
      final service = AiChangeExplanationService(
        client: MockClient((_) async {
          requests++;
          return http.Response('', 500);
        }),
        tokenStorage: storage,
      );

      final explanation = await service.explain(const [
        DiffLine(kind: DiffKind.unchanged, text: 'same'),
      ]);

      expect(explanation.summary, contains('No differences'));
      expect(storage.reads, 0);
      expect(requests, 0);
      service.dispose();
    },
  );
}
