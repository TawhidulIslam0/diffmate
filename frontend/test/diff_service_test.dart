import 'package:flutter_test/flutter_test.dart';
import 'package:diffmate/core/models/diff_line.dart';
import 'package:diffmate/core/services/diff_service.dart';

void main() {
  final diff = DiffService();
  test('detects added and removed lines', () {
    final result = diff.compare('alpha\nbeta', 'alpha\ngamma');
    expect(
        result.any(
            (line) => line.kind == DiffKind.removed && line.text == 'beta'),
        isTrue);
    expect(
        result
            .any((line) => line.kind == DiffKind.added && line.text == 'gamma'),
        isTrue);
  });
  test('ignore case option matches case-only differences', () {
    final result = diff.compare('Hello', 'hello', ignoreCase: true);
    expect(result.every((line) => line.kind == DiffKind.unchanged), isTrue);
  });
  test('word diff isolates separate changed terms', () {
    final result = diff.compareWords(
      'Hello world / Version 1.0',
      'Hello World / Version 1.1',
    );

    expect(
      result
          .where((segment) => segment.kind == DiffKind.removed)
          .map((segment) => segment.originalText)
          .toList(),
      ['world', '0'],
    );
    expect(
      result
          .where((segment) => segment.kind == DiffKind.added)
          .map((segment) => segment.revisedText)
          .toList(),
      ['World', '1'],
    );
  });
  test('empty content comparison returns empty line unchanged', () {
    final result = diff.compare('', '');
    expect(result.length, 1);
    expect(result.first.kind, DiffKind.unchanged);
  });
}
