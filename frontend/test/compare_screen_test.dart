import 'package:file_picker/file_picker.dart';
import 'package:diffmate/features/compare/compare_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('switches between text, image, and OCR comparison modes', (
    tester,
  ) async {
    FilePicker.platform = _UnusedFilePicker();
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CompareScreen())),
    );

    expect(find.text('Paste or type here...'), findsNWidgets(2));
    await tester.tap(find.text('Images'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Compare image pixels locally. Changed pixels appear in magenta.',
      ),
      findsOneWidget,
    );
    expect(find.text('Choose image'), findsNWidgets(2));

    await tester.tap(find.text('OCR'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Recognize text on this device, then compare the extracted text.',
      ),
      findsOneWidget,
    );
    expect(find.text('OCR and compare'), findsOneWidget);

    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    expect(find.text('Paste or type here...'), findsNWidgets(2));
  });
}

class _UnusedFilePicker extends FilePicker {
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => null;
}
