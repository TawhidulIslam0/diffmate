import 'package:flutter_test/flutter_test.dart';
import 'package:diffmate/core/models/diff_line.dart';
import 'package:diffmate/core/services/diff_service.dart';

void main() {
  final diff = DiffService();
  test('detects added and removed lines', () {
    final result = diff.compare('alpha\nbeta', 'alpha\ngamma');
    expect(result.any((line) => line.kind == DiffKind.removed && line.text == 'beta'), isTrue);
    expect(result.any((line) => line.kind == DiffKind.added && line.text == 'gamma'), isTrue);
  });
  test('ignore case option matches case-only differences', () {
    final result = diff.compare('Hello', 'hello', ignoreCase: true);
    expect(result.every((line) => line.kind == DiffKind.unchanged), isTrue);
  });
  test('empty content comparison returns empty line unchanged', () {
    final result = diff.compare('', '');
    expect(result.length, 1);
    expect(result.first.kind, DiffKind.unchanged);
  });
}
