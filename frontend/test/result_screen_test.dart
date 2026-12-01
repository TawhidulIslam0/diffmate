import 'package:diffmate/core/services/diff_service.dart';
import 'package:diffmate/features/compare/result_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('side-by-side view aligns replaced lines', (tester) async {
    const original = 'before\nold value\nafter';
    const revised = 'before\nnew value\nafter';

    await tester.pumpWidget(
      MaterialApp(
        home: ResultScreen(
          original: original,
          revised: revised,
          lines: DiffService().compare(original, revised),
          ignoreCase: false,
          ignoreWhitespace: false,
          saveToHistory: false,
        ),
      ),
    );

    await tester.tap(find.text('Side-by-side'));
    await tester.pumpAndSettle();

    final oldLine = find.byWidgetPredicate(
      (widget) =>
          widget is SelectableText &&
          widget.textSpan?.toPlainText() == 'old value',
    );
    final newLine = find.byWidgetPredicate(
      (widget) =>
          widget is SelectableText &&
          widget.textSpan?.toPlainText() == 'new value',
    );
    final oldRow = find.ancestor(
      of: oldLine,
      matching: find.byType(IntrinsicHeight),
    );
    final newRow = find.ancestor(
      of: newLine,
      matching: find.byType(IntrinsicHeight),
    );

    expect(oldRow, findsOneWidget);
    expect(newRow, findsOneWidget);
    expect(
      tester.widget<IntrinsicHeight>(oldRow),
      same(tester.widget<IntrinsicHeight>(newRow)),
    );
  });

  testWidgets('highlights changed terms and counts them', (tester) async {
    const original = 'Hello world / Version 1.0';
    const revised = 'Hello World / Version 1.1';

    await tester.pumpWidget(
      MaterialApp(
        home: ResultScreen(
          original: original,
          revised: revised,
          lines: DiffService().compare(original, revised),
          ignoreCase: false,
          ignoreWhitespace: false,
          saveToHistory: false,
        ),
      ),
    );

    expect(find.text('2 added'), findsOneWidget);
    expect(find.text('2 removed'), findsOneWidget);

    final originalText = tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .firstWhere((widget) => widget.textSpan?.toPlainText() == original);
    final revisedText = tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .firstWhere((widget) => widget.textSpan?.toPlainText() == revised);
    final originalHighlights = originalText.textSpan!.children!
        .where(
            (span) => span is TextSpan && span.style?.backgroundColor != null)
        .map((span) => (span as TextSpan).text)
        .toList();
    final revisedHighlights = revisedText.textSpan!.children!
        .where(
            (span) => span is TextSpan && span.style?.backgroundColor != null)
        .map((span) => (span as TextSpan).text)
        .toList();

    expect(originalHighlights, ['world', '0']);
    expect(revisedHighlights, ['World', '1']);
  });
}
