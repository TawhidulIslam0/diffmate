import 'package:flutter/material.dart';

import '../../core/services/diff_service.dart';
import '../../core/services/file_import_service.dart';
import 'image_compare_panel.dart';
import 'ocr_compare_panel.dart';
import 'result_screen.dart';

enum _CompareMode { text, images, ocr }

class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key});

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  final TextEditingController _original = TextEditingController();
  final TextEditingController _revised = TextEditingController();

  final DiffService _diff = DiffService();
  final FileImportService _import = FileImportService();

  bool _ignoreCase = false;
  bool _ignoreWhitespace = false;
  _CompareMode _mode = _CompareMode.text;

  String _leftName = 'Original';
  String _rightName = 'Changed';

  Future<void> _pick(bool left) async {
    try {
      final selected = await _import.pickTextFile();

      if (selected == null || !mounted) return;

      setState(() {
        if (left) {
          _original.text = selected.content;
          _leftName = selected.name;
        } else {
          _revised.text = selected.content;
          _rightName = selected.name;
        }
      });
    } catch (error) {
      if (!mounted) return;

      _message('Could not import file: $error');
    }
  }

  Future<void> _compare() async {
    if (_original.text.trim().isEmpty && _revised.text.trim().isEmpty) {
      _message('Enter or import text on either side first.');
      return;
    }

    try {
      final changes = _diff.compare(
        _original.text,
        _revised.text,
        ignoreCase: _ignoreCase,
        ignoreWhitespace: _ignoreWhitespace,
      );

      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder:
              (_) => ResultScreen(
                original: _original.text,
                revised: _revised.text,
                lines: changes,
                ignoreCase: _ignoreCase,
                ignoreWhitespace: _ignoreWhitespace,
              ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      _message('Comparison failed: $error');
    }
  }

  void _swap() {
    final originalText = _original.text;
    final originalName = _leftName;

    _original.text = _revised.text;
    _revised.text = originalText;

    _leftName = _rightName;
    _rightName = originalName;

    setState(() {});
  }

  void _clear() {
    _original.clear();
    _revised.clear();

    setState(() {
      _leftName = 'Original';
      _rightName = 'Changed';
    });
  }

  void _showComputerImportHelp() {
    showDialog<void>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Import a file from your computer'),
            content: const Text(
              'The Android emulator cannot browse your computer directly. '
              'Drag the file onto the running emulator to copy it to the emulator, '
              'then tap the upload icon and choose the file from Downloads. '
              'You can also copy the file to the emulator with Android Studio '
              'Device Explorer.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Got it'),
              ),
            ],
          ),
    );
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value), behavior: SnackBarBehavior.floating),
    );
  }

  Widget _editor({
    required String label,
    required TextEditingController controller,
    required bool left,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Import text, PDF, Word, or Excel (.xlsx) file',
              onPressed: () => _pick(left),
              icon: const Icon(Icons.upload_file),
            ),
          ],
        ),
        Expanded(
          child: TextField(
            controller: controller,
            expands: true,
            maxLines: null,
            minLines: null,
            textAlignVertical: TextAlignVertical.top,
            keyboardType: TextInputType.multiline,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              height: 1.5,
            ),
            decoration: InputDecoration(
              hintText: 'Paste or type here...',
              alignLabelWithHint: true,
              filled: true,
              contentPadding: const EdgeInsets.all(14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _textComparePanel() {
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 600;

              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _editor(
                        label: _leftName,
                        controller: _original,
                        left: true,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _editor(
                        label: _rightName,
                        controller: _revised,
                        left: false,
                      ),
                    ),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _editor(
                      label: _leftName,
                      controller: _original,
                      left: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _editor(
                      label: _rightName,
                      controller: _revised,
                      left: false,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            FilterChip(
              label: const Text('Ignore case'),
              selected: _ignoreCase,
              onSelected: (value) {
                setState(() {
                  _ignoreCase = value;
                });
              },
            ),
            FilterChip(
              label: const Text('Ignore whitespace'),
              selected: _ignoreWhitespace,
              onSelected: (value) {
                setState(() {
                  _ignoreWhitespace = value;
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _compare,
            icon: const Icon(Icons.compare_arrows),
            label: const Text('Find differences'),
          ),
        ),
        TextButton.icon(
          onPressed: _clear,
          icon: const Icon(Icons.clear),
          label: const Text('Clear'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'DiffMate',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Compare text, documents, and images',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_mode != _CompareMode.images)
                  IconButton(
                    onPressed: _swap,
                    tooltip: 'Swap inputs',
                    icon: const Icon(Icons.swap_horiz),
                  ),
                IconButton(
                  onPressed: _showComputerImportHelp,
                  tooltip: 'Import from your computer',
                  icon: const Icon(Icons.help_outline),
                ),
              ],
            ),

            const SizedBox(height: 14),
            SegmentedButton<_CompareMode>(
              segments: const [
                ButtonSegment<_CompareMode>(
                  value: _CompareMode.text,
                  icon: Icon(Icons.text_fields),
                  label: Text('Text'),
                ),
                ButtonSegment<_CompareMode>(
                  value: _CompareMode.images,
                  icon: Icon(Icons.image_outlined),
                  label: Text('Images'),
                ),
                ButtonSegment<_CompareMode>(
                  value: _CompareMode.ocr,
                  icon: Icon(Icons.document_scanner_outlined),
                  label: Text('OCR'),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (selection) {
                setState(() => _mode = selection.first);
              },
            ),
            const SizedBox(height: 12),
            Expanded(
              child: switch (_mode) {
                _CompareMode.text => _textComparePanel(),
                _CompareMode.images => const ImageComparePanel(),
                _CompareMode.ocr => const OcrComparePanel(),
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _original.dispose();
    _revised.dispose();

    super.dispose();
  }
}
