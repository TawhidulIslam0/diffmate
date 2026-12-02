import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart' as xlsx;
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
    expect(picker.requestedExtensions, contains('docx'));
    expect(picker.requestedExtensions, contains('xlsx'));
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

  test('extracts paragraphs and tabs from a DOCX document', () async {
    final bytes = _docxWithText();
    final picker = _MemoryFilePicker(
      PlatformFile(name: 'report.docx', size: bytes.length, bytes: bytes),
    );

    final imported = await FileImportService(picker: picker).pickTextFile();

    expect(imported?.name, 'report.docx');
    expect(imported?.content, 'First paragraph\nSecond\tparagraph');
  });

  test('explains when a Word document has no extractable text', () async {
    final bytes = Uint8List.fromList([0x50, 0x4b]);
    final picker = _MemoryFilePicker(
      PlatformFile(name: 'empty.DOCX', size: bytes.length, bytes: bytes),
    );

    await expectLater(
      FileImportService(
        picker: picker,
        docxTextExtractor: (_, __) async => '  ',
      ).pickTextFile(),
      throwsA(
        isA<DocxImportException>().having(
          (error) => error.message,
          'message',
          contains('contains no extractable text'),
        ),
      ),
    );
  });

  test('extracts cells and preserves worksheet boundaries in XLSX', () async {
    final bytes = _xlsxWithData();
    final picker = _MemoryFilePicker(
      PlatformFile(name: 'sales.xlsx', size: bytes.length, bytes: bytes),
    );

    final imported = await FileImportService(picker: picker).pickTextFile();

    expect(imported?.name, 'sales.xlsx');
    expect(
      imported?.content,
      'Sheet: Sales\nProduct\tQuantity\nNotebook\t12\n\n'
      'Sheet: Summary\nTotal\t12',
    );
  });

  test('explains when an Excel workbook has no cell content', () async {
    final bytes = Uint8List.fromList([0x50, 0x4b]);
    final picker = _MemoryFilePicker(
      PlatformFile(name: 'empty.XLSX', size: bytes.length, bytes: bytes),
    );

    await expectLater(
      FileImportService(
        picker: picker,
        excelTextExtractor: (_, __) async => '  ',
      ).pickTextFile(),
      throwsA(
        isA<ExcelImportException>().having(
          (error) => error.message,
          'message',
          contains('contains no cell text or values'),
        ),
      ),
    );
  });
}

Uint8List _docxWithText() {
  const xml = '''
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    <w:p><w:r><w:t>First paragraph</w:t></w:r></w:p>
    <w:p><w:r><w:t>Second</w:t><w:tab/><w:t>paragraph</w:t></w:r></w:p>
  </w:body>
</w:document>
''';
  final documentXml = utf8.encode(xml);
  final archive =
      Archive()..addFile(
        ArchiveFile('word/document.xml', documentXml.length, documentXml),
      );
  final encoded = ZipEncoder().encode(archive);
  if (encoded == null) throw StateError('Could not encode test DOCX archive.');
  return Uint8List.fromList(encoded);
}

Uint8List _xlsxWithData() {
  final workbook = xlsx.Excel.createExcel();
  workbook.rename('Sheet1', 'Sales');
  workbook['Sales'].appendRow([
    xlsx.TextCellValue('Product'),
    xlsx.TextCellValue('Quantity'),
  ]);
  workbook['Sales'].appendRow([
    xlsx.TextCellValue('Notebook'),
    const xlsx.IntCellValue(12),
  ]);
  workbook['Summary'].appendRow([
    xlsx.TextCellValue('Total'),
    const xlsx.IntCellValue(12),
  ]);
  final bytes = workbook.encode();
  if (bytes == null) throw StateError('Could not encode test XLSX workbook.');
  return Uint8List.fromList(bytes);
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
