import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../core/services/diff_service.dart';
import '../../core/services/ocr_comparison_service.dart';
import 'result_screen.dart';

class OcrComparePanel extends StatefulWidget {
  const OcrComparePanel({super.key});

  @override
  State<OcrComparePanel> createState() => _OcrComparePanelState();
}

class _OcrComparePanelState extends State<OcrComparePanel> {
  final _ocr = OcrComparisonService();
  final _diff = DiffService();
  Uint8List? _originalBytes;
  Uint8List? _changedBytes;
  String _originalName = 'Original image or PDF';
  String _changedName = 'Changed image or PDF';
  TextRecognitionScript _script = TextRecognitionScript.latin;
  bool _isComparing = false;

  Future<void> _pickFile({required bool original}) async {
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'pdf'],
        withData: true,
      );
      if (selection == null || selection.files.isEmpty || !mounted) return;

      final file = selection.files.single;
      if (file.size > OcrComparisonService.maxFileBytes) {
        throw const OcrComparisonException(
          'Each file must be smaller than 30 MB.',
        );
      }
      final bytes =
          file.bytes ??
          (file.path != null ? await File(file.path!).readAsBytes() : null);
      if (bytes == null) {
        throw const OcrComparisonException(
          'The selected file could not be read.',
        );
      }

      setState(() {
        if (original) {
          _originalBytes = bytes;
          _originalName = file.name;
        } else {
          _changedBytes = bytes;
          _changedName = file.name;
        }
      });
    } catch (error) {
      if (mounted) _showMessage('Could not import file: $error');
    }
  }

  Future<void> _recognizeAndCompare() async {
    final original = _originalBytes;
    final changed = _changedBytes;
    if (original == null || changed == null) {
      _showMessage('Choose both files before comparing.');
      return;
    }

    setState(() => _isComparing = true);
    try {
      final originalText = await _ocr.extractText(
        original,
        _originalName,
        script: _script,
      );
      final changedText = await _ocr.extractText(
        changed,
        _changedName,
        script: _script,
      );
      final lines = _diff.compare(originalText, changedText);
      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => ResultScreen(
                original: originalText,
                revised: changedText,
                lines: lines,
                ignoreCase: false,
                ignoreWhitespace: false,
              ),
        ),
      );
    } catch (error) {
      if (mounted) _showMessage('OCR comparison failed: $error');
    } finally {
      if (mounted) setState(() => _isComparing = false);
    }
  }

  Widget _fileCard({
    required bool original,
    required BoxConstraints constraints,
  }) {
    final bytes = original ? _originalBytes : _changedBytes;
    final name = original ? _originalName : _changedName;
    final isPdf = name.toLowerCase().endsWith('.pdf');
    final colors = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              original ? 'Original' : 'Changed',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: constraints.maxWidth >= 600 ? 180 : 120,
              child:
                  bytes == null
                      ? DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.document_scanner_outlined,
                          size: 38,
                          color: colors.onSurfaceVariant,
                        ),
                      )
                      : isPdf
                      ? DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.picture_as_pdf_outlined, size: 36),
                            const SizedBox(height: 4),
                            Text(
                              'PDF · all pages will be scanned',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      )
                      : ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          bytes,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          errorBuilder:
                              (context, error, stackTrace) => const Center(
                                child: Text('Preview unavailable'),
                              ),
                        ),
                      ),
            ),
            const SizedBox(height: 8),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed:
                  _isComparing ? null : () => _pickFile(original: original),
              icon: const Icon(Icons.upload_file),
              label: Text(bytes == null ? 'Choose file' : 'Change file'),
            ),
          ],
        ),
      ),
    );
  }

  String _scriptLabel(TextRecognitionScript script) {
    return switch (script) {
      TextRecognitionScript.latin => 'Latin',
      TextRecognitionScript.chinese => 'Chinese',
      TextRecognitionScript.devanagiri => 'Devanagari',
      TextRecognitionScript.japanese => 'Japanese',
      TextRecognitionScript.korean => 'Korean',
    };
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cards =
            constraints.maxWidth >= 600
                ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _fileCard(
                        original: true,
                        constraints: constraints,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _fileCard(
                        original: false,
                        constraints: constraints,
                      ),
                    ),
                  ],
                )
                : Column(
                  children: [
                    _fileCard(original: true, constraints: constraints),
                    _fileCard(original: false, constraints: constraints),
                  ],
                );

        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Recognize text on this device, then compare the extracted text.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              cards,
              const SizedBox(height: 4),
              Row(
                children: [
                  const Text('OCR script'),
                  const SizedBox(width: 12),
                  DropdownButton<TextRecognitionScript>(
                    value: _script,
                    onChanged:
                        _isComparing
                            ? null
                            : (script) {
                              if (script != null) {
                                setState(() => _script = script);
                              }
                            },
                    items: [
                      for (final script in TextRecognitionScript.values)
                        DropdownMenuItem(
                          value: script,
                          child: Text(_scriptLabel(script)),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 4),
              FilledButton.icon(
                onPressed: _isComparing ? null : _recognizeAndCompare,
                icon:
                    _isComparing
                        ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Icon(Icons.document_scanner_outlined),
                label: Text(
                  _isComparing ? 'Recognizing text...' : 'OCR and compare',
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
