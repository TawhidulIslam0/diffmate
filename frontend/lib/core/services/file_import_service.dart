import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart' as xlsx;
import 'package:file_picker/file_picker.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:xml/xml.dart';

class ImportedText {
  const ImportedText({required this.name, required this.content});
  final String name;
  final String content;
}

typedef PdfTextExtractor =
    Future<String> Function(Uint8List bytes, String name);
typedef DocxTextExtractor =
    Future<String> Function(Uint8List bytes, String name);
typedef ExcelTextExtractor =
    Future<String> Function(Uint8List bytes, String name);

class PdfImportException implements Exception {
  const PdfImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class DocxImportException implements Exception {
  const DocxImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ExcelImportException implements Exception {
  const ExcelImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FileImportService {
  FileImportService({
    FilePicker? picker,
    PdfTextExtractor? pdfTextExtractor,
    DocxTextExtractor? docxTextExtractor,
    ExcelTextExtractor? excelTextExtractor,
  }) : _picker = picker ?? FilePicker.platform,
       _pdfTextExtractor = pdfTextExtractor ?? _extractPdfText,
       _docxTextExtractor = docxTextExtractor ?? _extractDocxText,
       _excelTextExtractor = excelTextExtractor ?? _extractExcelText;

  final FilePicker _picker;
  final PdfTextExtractor _pdfTextExtractor;
  final DocxTextExtractor _docxTextExtractor;
  final ExcelTextExtractor _excelTextExtractor;

  Future<ImportedText?> pickTextFile() async {
    final selection = await _picker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'txt',
        'md',
        'json',
        'xml',
        'html',
        'csv',
        'log',
        'yaml',
        'yml',
        'sql',
        'js',
        'ts',
        'py',
        'dart',
        'css',
        'pdf',
        'docx',
        'xlsx',
      ],
      withData: true,
    );
    if (selection == null || selection.files.isEmpty) return null;
    final file = selection.files.single;
    final bytes =
        file.bytes ??
        (file.path != null ? await File(file.path!).readAsBytes() : null);
    if (bytes == null) return null;

    final isPdf = file.name.toLowerCase().endsWith('.pdf');
    final isDocx = file.name.toLowerCase().endsWith('.docx');
    final isExcel = file.name.toLowerCase().endsWith('.xlsx');
    final content = switch ((isPdf, isDocx, isExcel)) {
      (true, _, _) => await _pdfTextExtractor(bytes, file.name),
      (_, true, _) => await _docxTextExtractor(bytes, file.name),
      (_, _, true) => await _excelTextExtractor(bytes, file.name),
      _ => utf8.decode(bytes, allowMalformed: true),
    };

    if (isPdf && content.trim().isEmpty) {
      throw const PdfImportException(
        'This PDF contains no selectable text. Scanned PDFs require OCR, '
        'which is not supported yet.',
      );
    }

    if (isDocx && content.trim().isEmpty) {
      throw const DocxImportException(
        'This Word document contains no extractable text. '
        'Only text in .docx files is supported.',
      );
    }

    if (isExcel && content.trim().isEmpty) {
      throw const ExcelImportException(
        'This Excel workbook contains no cell text or values.',
      );
    }

    return ImportedText(name: file.name, content: content);
  }

  static Future<String> _extractPdfText(Uint8List bytes, String name) async {
    late final PdfDocument document;
    try {
      document = await PdfDocument.openData(bytes, sourceName: name);
    } catch (error) {
      throw PdfImportException(
        'Could not open "$name". It may be password-protected or damaged. '
        'Details: $error',
      );
    }

    try {
      final pageTexts = <String>[];
      for (final page in document.pages) {
        final text = (await page.loadText()).fullText;
        if (text.trim().isNotEmpty) pageTexts.add(text);
      }
      return pageTexts.join('\n\n').trim();
    } catch (error) {
      throw PdfImportException('Could not extract text from "$name": $error');
    } finally {
      await document.dispose();
    }
  }

  static const _wordProcessingMlNamespace =
      'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

  static Future<String> _extractDocxText(Uint8List bytes, String name) async {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      final documentFile = archive.findFile('word/document.xml');
      if (documentFile == null || documentFile.content is! List<int>) {
        throw const DocxImportException(
          'Could not find Word document content in this .docx file.',
        );
      }

      final xml = utf8.decode(documentFile.content as List<int>);
      final document = XmlDocument.parse(xml);
      final paragraphs =
          document.rootElement.descendants
              .whereType<XmlElement>()
              .where(
                (element) =>
                    element.name.local == 'p' &&
                    element.name.namespaceUri == _wordProcessingMlNamespace,
              )
              .map(_extractParagraphText)
              .toList();
      return paragraphs.join('\n').trim();
    } on DocxImportException {
      rethrow;
    } catch (error) {
      throw DocxImportException(
        'Could not read "$name". Make sure it is a valid, unencrypted '
        '.docx file. Details: $error',
      );
    }
  }

  static String _extractParagraphText(XmlElement paragraph) {
    final text = StringBuffer();
    for (final element in paragraph.descendants.whereType<XmlElement>()) {
      if (element.name.namespaceUri != _wordProcessingMlNamespace) continue;

      switch (element.name.local) {
        case 't':
          text.write(element.innerText);
        case 'tab':
          text.write('\t');
        case 'br':
        case 'cr':
          text.write('\n');
      }
    }
    return text.toString();
  }

  static const _maxExcelCells = 250000;

  static Future<String> _extractExcelText(Uint8List bytes, String name) async {
    try {
      final workbook = xlsx.Excel.decodeBytes(bytes);
      final sheets = workbook.sheets.entries.toList();
      if (sheets.isEmpty) {
        throw const ExcelImportException(
          'This Excel file does not contain any worksheets.',
        );
      }

      var totalCells = 0;
      final workbookText = StringBuffer();
      for (final entry in sheets) {
        final sheet = entry.value;
        final cellCount = sheet.maxRows * sheet.maxColumns;
        totalCells += cellCount;
        if (totalCells > _maxExcelCells) {
          throw const ExcelImportException(
            'This workbook is too large to compare in the app. '
            'The supported limit is 250,000 cells.',
          );
        }

        final rows = sheet.rows;
        final lines = <String>[];
        for (final row in rows) {
          final values =
              row.map((cell) => cell?.value?.toString() ?? '').toList();
          while (values.isNotEmpty && values.last.isEmpty) {
            values.removeLast();
          }
          lines.add(values.join('\t'));
        }

        if (lines.every((line) => line.isEmpty)) continue;
        if (workbookText.isNotEmpty) workbookText.write('\n\n');
        workbookText
          ..write('Sheet: ${entry.key}\n')
          ..write(lines.join('\n'));
      }
      return workbookText.toString().trim();
    } on ExcelImportException {
      rethrow;
    } catch (error) {
      throw ExcelImportException(
        'Could not read "$name". Make sure it is a valid, unencrypted '
        '.xlsx workbook. Details: $error',
      );
    }
  }
}
