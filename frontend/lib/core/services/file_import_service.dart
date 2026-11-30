import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';

class ImportedText {
  const ImportedText({required this.name, required this.content});
  final String name;
  final String content;
}

class FileImportService {
  Future<ImportedText?> pickTextFile() async {
    final selection = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'md', 'json', 'xml', 'html', 'csv', 'log', 'yaml', 'yml', 'sql', 'js', 'ts', 'py', 'dart', 'css'],
      withData: true,
    );
    if (selection == null || selection.files.isEmpty) return null;
    final file = selection.files.single;
    final bytes = file.bytes ?? (file.path != null ? await File(file.path!).readAsBytes() : null);
    if (bytes == null) return null;
    return ImportedText(name: file.name, content: utf8.decode(bytes, allowMalformed: true));
  }
}
