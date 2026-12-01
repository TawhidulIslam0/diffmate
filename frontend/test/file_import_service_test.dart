import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:diffmate/core/services/file_import_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('imports selected file bytes as text', () async {
    const contents = 'computer file contents\nsecond line';
    final bytes = Uint8List.fromList(utf8.encode(contents));
    final picker = _MemoryFilePicker(
      PlatformFile(name: 'from-computer.txt', size: bytes.length, bytes: bytes),
    );

    final imported = await FileImportService(picker: picker).pickTextFile();

    expect(imported?.name, 'from-computer.txt');
    expect(imported?.content, contents);
    expect(picker.requestedWithData, isTrue);
    expect(picker.requestedExtensions, contains('pdf'));
  });

  test('extracts PDF text instead of decoding PDF bytes as UTF-8', () async {
    final bytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46]);
    final picker = _MemoryFilePicker(
      PlatformFile(name: 'report.PDF', size: bytes.length, bytes: bytes),
    );
    var extractorCalled = false;

    final imported =
        await FileImportService(
          picker: picker,
          pdfTextExtractor: (selectedBytes, name) async {
            extractorCalled = true;
            expect(selectedBytes, bytes);
            expect(name, 'report.PDF');
            return 'Extracted report text';
          },
        ).pickTextFile();

    expect(extractorCalled, isTrue);
    expect(imported?.name, 'report.PDF');
    expect(imported?.content, 'Extracted report text');
  });

  test('explains that PDFs without selectable text need OCR', () async {
    final bytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46]);
    final picker = _MemoryFilePicker(
      PlatformFile(name: 'scanned.pdf', size: bytes.length, bytes: bytes),
    );

    await expectLater(
      FileImportService(
        picker: picker,
        pdfTextExtractor: (_, __) async => '  ',
      ).pickTextFile(),
      throwsA(
        isA<PdfImportException>().having(
          (error) => error.message,
          'message',
          contains('Scanned PDFs require OCR'),
        ),
      ),
    );
  });
}

class _MemoryFilePicker extends FilePicker {
  _MemoryFilePicker(this.file);

  final PlatformFile file;
  bool requestedWithData = false;
  List<String>? requestedExtensions;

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
  }) async {
    requestedWithData = withData;
    requestedExtensions = allowedExtensions;
    return FilePickerResult([file]);
  }
}
