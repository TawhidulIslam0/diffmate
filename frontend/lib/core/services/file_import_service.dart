import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:pdfrx/pdfrx.dart';

class ImportedText {
  const ImportedText({required this.name, required this.content});
  final String name;
  final String content;
}

typedef PdfTextExtractor =
    Future<String> Function(Uint8List bytes, String name);

class PdfImportException implements Exception {
  const PdfImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FileImportService {
  FileImportService({FilePicker? picker, PdfTextExtractor? pdfTextExtractor})
    : _picker = picker ?? FilePicker.platform,
      _pdfTextExtractor = pdfTextExtractor ?? _extractPdfText;

  final FilePicker _picker;
  final PdfTextExtractor _pdfTextExtractor;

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
    final content =
        isPdf
            ? await _pdfTextExtractor(bytes, file.name)
            : utf8.decode(bytes, allowMalformed: true);

    if (isPdf && content.trim().isEmpty) {
      throw const PdfImportException(
        'This PDF contains no selectable text. Scanned PDFs require OCR, '
        'which is not supported yet.',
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
}
