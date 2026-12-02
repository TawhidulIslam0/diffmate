import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/services/image_comparison_service.dart';

class ImageComparePanel extends StatefulWidget {
  const ImageComparePanel({super.key});

  @override
  State<ImageComparePanel> createState() => _ImageComparePanelState();
}

class _ImageComparePanelState extends State<ImageComparePanel> {
  final _comparisonService = ImageComparisonService();
  Uint8List? _originalBytes;
  Uint8List? _changedBytes;
  String _originalName = 'Original image';
  String _changedName = 'Changed image';
  ImageComparisonResult? _result;
  bool _isComparing = false;

  Future<void> _pickImage({required bool original}) async {
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
        withData: true,
      );
      if (selection == null || selection.files.isEmpty) return;

      final file = selection.files.single;
      if (file.size > ImageComparisonService.maxInputBytes) {
        throw const ImageComparisonException(
          'Each image must be smaller than 30 MB.',
        );
      }
      final bytes =
          file.bytes ??
          (file.path != null ? await File(file.path!).readAsBytes() : null);
      if (bytes == null) {
        throw const ImageComparisonException(
          'The selected image could not be read.',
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
        _result = null;
      });
    } catch (error) {
      if (mounted) _showMessage('Could not import image: $error');
    }
  }

  Future<void> _compareImages() async {
    final original = _originalBytes;
    final changed = _changedBytes;
    if (original == null || changed == null) {
      _showMessage('Choose both images before comparing.');
      return;
    }

    setState(() {
      _isComparing = true;
      _result = null;
    });
    try {
      final result = await _comparisonService.compare(original, changed);
      if (!mounted) return;
      setState(() => _result = result);
    } catch (error) {
      if (mounted) _showMessage('Image comparison failed: $error');
    } finally {
      if (mounted) setState(() => _isComparing = false);
    }
  }

  Future<void> _shareDifference() async {
    final result = _result;
    if (result == null) return;

    try {
      await Share.shareXFiles(
        [XFile.fromData(result.differencePng, mimeType: 'image/png')],
        text:
            'DiffMate image difference '
            '(${(result.changedPercent * 100).toStringAsFixed(2)}% changed)',
        fileNameOverrides: const ['diffmate-image-difference.png'],
      );
    } catch (error) {
      if (mounted) _showMessage('Could not share difference image: $error');
    }
  }

  Widget _imagePickerCard({
    required bool original,
    required BoxConstraints constraints,
  }) {
    final bytes = original ? _originalBytes : _changedBytes;
    final name = original ? _originalName : _changedName;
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
              height: constraints.maxWidth >= 600 ? 190 : 130,
              child:
                  bytes == null
                      ? DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.image_outlined,
                          size: 38,
                          color: colors.onSurfaceVariant,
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
                  _isComparing ? null : () => _pickImage(original: original),
              icon: const Icon(Icons.upload_file),
              label: Text(bytes == null ? 'Choose image' : 'Change image'),
            ),
          ],
        ),
      ),
    );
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
                      child: _imagePickerCard(
                        original: true,
                        constraints: constraints,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _imagePickerCard(
                        original: false,
                        constraints: constraints,
                      ),
                    ),
                  ],
                )
                : Column(
                  children: [
                    _imagePickerCard(original: true, constraints: constraints),
                    _imagePickerCard(original: false, constraints: constraints),
                  ],
                );

        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Compare image pixels locally. Changed pixels appear in magenta.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              cards,
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _isComparing ? null : _compareImages,
                icon:
                    _isComparing
                        ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Icon(Icons.compare_arrows),
                label: Text(_isComparing ? 'Comparing...' : 'Find differences'),
              ),
              if (_result case final result?) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Difference map',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${(result.changedPercent * 100).toStringAsFixed(2)}% changed · '
                          '${result.changedPixels} of ${result.totalPixels} pixels · '
                          '${result.width} × ${result.height}',
                        ),
                        if (_originalBytes != null &&
                            _changedBytes != null &&
                            (result.originalWidth != result.changedWidth ||
                                result.originalHeight != result.changedHeight))
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              'Image sizes differ; unmatched outer pixels count as changes.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.memory(
                            result.differencePng,
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _shareDifference,
                            icon: const Icon(Icons.share),
                            label: const Text('Share difference image'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
