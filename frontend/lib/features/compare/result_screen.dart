import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/models/diff_line.dart';
import '../../core/models/comparison_record.dart';
import '../../core/services/diff_service.dart';
import '../../core/services/local_database.dart';
import '../../core/services/cloud_sync_service.dart';
import '../../core/services/ai_change_explanation_service.dart';

class _SideBySideRow {
  const _SideBySideRow({this.original, this.revised});

  final DiffLine? original;
  final DiffLine? revised;

  bool get isUnchanged =>
      original?.kind == DiffKind.unchanged &&
      revised?.kind == DiffKind.unchanged;
}

class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.original,
    required this.revised,
    required this.lines,
    required this.ignoreCase,
    required this.ignoreWhitespace,
    this.saveToHistory = true,
  });
  final String original, revised;
  final List<DiffLine> lines;
  final bool ignoreCase, ignoreWhitespace;
  final bool saveToHistory;
  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  final DiffService _diff = DiffService();
  final CloudSyncService _cloudSync = CloudSyncService();
  final AiChangeExplanationService _aiExplanationService =
      AiChangeExplanationService();
  late final Map<DiffLine, List<DiffSegment>> _lineSegments;
  late final int _added;
  late final int _removed;
  bool _unified = true;
  bool _hideUnchanged = false;
  bool _explaining = false;

  @override
  void initState() {
    super.initState();
    _indexWordDiff();
    if (widget.saveToHistory) _saveToHistory();
  }

  List<DiffLine> get _visible =>
      _hideUnchanged
          ? widget.lines
              .where((line) => line.kind != DiffKind.unchanged)
              .toList()
          : widget.lines;

  void _indexWordDiff() {
    final lineSegments = <DiffLine, List<DiffSegment>>{};
    var added = 0;
    var removed = 0;
    for (final row in _sideBySideRows) {
      final segments = _segmentsForPair(row.original, row.revised);
      if (row.original != null) lineSegments[row.original!] = segments;
      if (row.revised != null) lineSegments[row.revised!] = segments;
      for (final segment in segments) {
        if (segment.kind == DiffKind.added &&
            segment.revisedText.trim().isNotEmpty) {
          added++;
        } else if (segment.kind == DiffKind.removed &&
            segment.originalText.trim().isNotEmpty) {
          removed++;
        }
      }
    }
    _lineSegments = lineSegments;
    _added = added;
    _removed = removed;
  }

  List<DiffSegment> _segmentsForPair(DiffLine? original, DiffLine? revised) =>
      _diff.compareWords(
        original?.text ?? '',
        revised?.text ?? '',
        ignoreCase: widget.ignoreCase,
        ignoreWhitespace: widget.ignoreWhitespace,
      );

  List<DiffSegment> _segmentsForLine(DiffLine line) {
    return _lineSegments[line] ??
        _segmentsForPair(
          line.kind == DiffKind.removed ? line : null,
          line.kind == DiffKind.added ? line : null,
        );
  }

  Color _wordHighlightColor(DiffKind kind, BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (kind == DiffKind.removed) {
      return dark ? const Color(0xFF9A4144) : const Color(0xFFFFB8B8);
    }
    return dark ? const Color(0xFF23794C) : const Color(0xFFACE5BE);
  }

  TextSpan _highlightedText(
    List<DiffSegment> segments, {
    required bool original,
  }) {
    return TextSpan(
      children: [
        for (final segment in segments)
          if ((original ? segment.originalText : segment.revisedText)
              .isNotEmpty)
            TextSpan(
              text: original ? segment.originalText : segment.revisedText,
              style:
                  segment.kind == DiffKind.unchanged
                      ? null
                      : TextStyle(
                        backgroundColor: _wordHighlightColor(
                          segment.kind,
                          context,
                        ),
                        fontWeight: FontWeight.w700,
                      ),
            ),
      ],
    );
  }

  List<_SideBySideRow> get _sideBySideRows {
    final rows = <_SideBySideRow>[];
    var index = 0;
    while (index < widget.lines.length) {
      final line = widget.lines[index];
      if (line.kind == DiffKind.unchanged) {
        if (!_hideUnchanged) {
          rows.add(_SideBySideRow(original: line, revised: line));
        }
        index++;
        continue;
      }

      final removed = <DiffLine>[];
      final added = <DiffLine>[];
      while (index < widget.lines.length &&
          widget.lines[index].kind != DiffKind.unchanged) {
        final changedLine = widget.lines[index];
        if (changedLine.kind == DiffKind.removed) {
          removed.add(changedLine);
        } else if (changedLine.kind == DiffKind.added) {
          added.add(changedLine);
        } else {
          removed.add(changedLine);
          added.add(changedLine);
        }
        index++;
      }

      final rowCount =
          removed.length > added.length ? removed.length : added.length;
      for (var row = 0; row < rowCount; row++) {
        rows.add(
          _SideBySideRow(
            original: row < removed.length ? removed[row] : null,
            revised: row < added.length ? added[row] : null,
          ),
        );
      }
    }
    return rows;
  }

  Color _color(DiffKind kind, BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    switch (kind) {
      case DiffKind.added:
        return dark ? const Color(0xFF174D34) : const Color(0xFFE0F5E8);
      case DiffKind.removed:
        return dark ? const Color(0xFF5B2527) : const Color(0xFFFCE4E4);
      case DiffKind.modified:
        return dark ? const Color(0xFF554616) : const Color(0xFFFFF2C8);
      case DiffKind.unchanged:
        return Theme.of(context).colorScheme.surface;
    }
  }

  String _plain() => _visible
      .map((line) {
        final prefix =
            line.kind == DiffKind.added
                ? '+ '
                : line.kind == DiffKind.removed
                ? '- '
                : '  ';
        return '$prefix${line.text}';
      })
      .join('\n');

  Future<void> _saveToHistory() async {
    final now = DateTime.now();
    final title = 'Comparison ${now.toLocal().toString().substring(0, 16)}';
    try {
      await LocalDatabase.instance.save(
        ComparisonRecord(
          title: title,
          originalText: widget.original,
          revisedText: widget.revised,
          createdAt: now,
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save to local history: $error')),
        );
      }
      return;
    }

    try {
      await _cloudSync.syncIfEnabled();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Comparison is saved locally, but cloud sync failed: $error',
            ),
          ),
        );
      }
    }
  }

  Future<void> _explainChanges() async {
    setState(() => _explaining = true);
    try {
      final account = await _cloudSync.getAccount();
      if (!mounted) return;
      if (!account.isPro) {
        await showDialog<void>(
          context: context,
          builder:
              (context) => AlertDialog(
                title: const Text('Pro feature'),
                content: const Text(
                  'Change explanations are available with a server-verified Pro '
                  'plan.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('OK'),
                  ),
                ],
              ),
        );
        return;
      }

      final accepted = await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Send changed text to AI?'),
              content: const Text(
                'If you continue, up to 20 changed-line excerpts (up to 400 '
                'characters each) will be sent to Google Gemini through DiffMate’s '
                'API. Unchanged text and full documents are not sent. Do not use '
                'this feature with sensitive or confidential text. If there are '
                'no differences, nothing is sent.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Continue'),
                ),
              ],
            ),
      );
      if (accepted != true || !mounted) return;

      final explanation = await _aiExplanationService.explain(widget.lines);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Change explanation'),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(explanation.summary),
                    if (explanation.details.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      for (final detail in explanation.details)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text('- $detail'),
                        ),
                      if (explanation.omittedChangeCount > 0)
                        Text(
                          '${explanation.omittedChangeCount} additional changes '
                          'were not included in the AI request.',
                        ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      'AI-generated from changed snippets only. It may be '
                      'inaccurate; verify the explanation against the highlighted '
                      'diff.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not generate AI explanation: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _explaining = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _plain()));
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Comparison copied')));
    }
  }

  Future<void> _export() async {
    final timestamp =
        DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Export comparison',
        fileName: 'diffmate-comparison-$timestamp.txt',
        type: FileType.custom,
        allowedExtensions: const ['txt'],
        bytes: Uint8List.fromList(utf8.encode(_plain())),
      );
      if (path != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Comparison exported as a text file')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not export comparison: $error')),
        );
      }
    }
  }

  Future<void> _merge(bool useRevised) async {
    final merged = useRevised ? widget.revised : widget.original;
    await Clipboard.setData(ClipboardData(text: merged));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${useRevised ? 'Revised' : 'Original'} text copied as merged result',
          ),
        ),
      );
    }
  }

  Widget _row(DiffLine line, int index) {
    final original = line.kind == DiffKind.removed;
    final segments = _segmentsForLine(line);
    return Container(
      color: _color(line.kind, context),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 36,
            child: Text(
              '${line.originalLine ?? line.revisedLine ?? ''}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontFamily: 'monospace',
                fontSize: 11,
              ),
            ),
          ),
          SizedBox(
            width: 20,
            child: Text(
              line.kind == DiffKind.added
                  ? '+'
                  : line.kind == DiffKind.removed
                  ? '−'
                  : ' ',
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
          Expanded(
            child: SelectableText.rich(
              _highlightedText(segments, original: original),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paneHeader(String title, int lineCount) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      child: Text(
        '$title  ·  $lineCount lines',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
      ),
    ),
  );

  Widget _sideBySideCell(
    DiffLine? line, {
    required bool original,
    required List<DiffSegment> segments,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final lineNumber =
        line == null
            ? null
            : original
            ? line.originalLine
            : line.revisedLine;
    final marker =
        line == null
            ? ''
            : line.kind == DiffKind.added
            ? '+'
            : line.kind == DiffKind.removed
            ? '−'
            : ' ';
    return Expanded(
      child: Container(
        color: line == null ? colorScheme.surface : _color(line.kind, context),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 26,
              child: Text(
                lineNumber?.toString() ?? '',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontFamily: 'monospace',
                  fontSize: 10,
                ),
              ),
            ),
            SizedBox(
              width: 14,
              child: Text(
                marker,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
            ),
            Expanded(
              child: SelectableText.rich(
                _highlightedText(segments, original: original),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSideBySide() {
    final originalLineCount = widget.original.split('\n').length;
    final revisedLineCount = widget.revised.split('\n').length;
    final rows = _sideBySideRows;
    final headerColor = Theme.of(context).colorScheme.surfaceContainerHighest;

    return Column(
      children: [
        Container(
          color: headerColor,
          child: Row(
            children: [
              _paneHeader('Original', originalLineCount),
              const VerticalDivider(width: 1, thickness: 1),
              _paneHeader('Revised', revisedLineCount),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final row = rows[index];
              final segments = _segmentsForPair(row.original, row.revised);
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _sideBySideCell(
                      row.original,
                      original: true,
                      segments: segments,
                    ),
                    const VerticalDivider(width: 1, thickness: 1),
                    _sideBySideCell(
                      row.revised,
                      original: false,
                      segments: segments,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comparison results'),
        actions: [
          IconButton(
            onPressed: _copy,
            tooltip: 'Copy',
            icon: const Icon(Icons.copy),
          ),
          IconButton(
            onPressed: _export,
            tooltip: 'Export as text file',
            icon: const Icon(Icons.file_download_outlined),
          ),
          IconButton(
            onPressed:
                () => Share.share(_plain(), subject: 'DiffMate comparison'),
            tooltip: 'Share',
            icon: const Icon(Icons.share),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          children: [
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Chip(
                            avatar: const Icon(
                              Icons.add_circle_outline,
                              size: 18,
                            ),
                            label: Text('$_added added'),
                            visualDensity: VisualDensity.compact,
                          ),
                          Chip(
                            avatar: const Icon(
                              Icons.remove_circle_outline,
                              size: 18,
                            ),
                            label: Text('$_removed removed'),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Tooltip(
                      message: 'Hide unchanged lines',
                      child: FilterChip(
                        label: const Text('Hide same'),
                        selected: _hideUnchanged,
                        onSelected:
                            (value) => setState(() => _hideUnchanged = value),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _explaining ? null : _explainChanges,
                icon:
                    _explaining
                        ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Icon(Icons.auto_awesome_outlined),
                label: Text(
                  _explaining
                      ? 'Generating AI explanation...'
                      : 'Explain changes with AI · Pro',
                ),
              ),
            ),
            Text(
              'Generated on-device; this feature does not send comparison text.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.view_agenda_outlined),
                  label: Text('Unified'),
                ),
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.view_column_outlined),
                  label: Text('Side-by-side'),
                ),
              ],
              selected: {_unified},
              onSelectionChanged:
                  (value) => setState(() => _unified = value.first),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child:
                      _unified
                          ? ListView.builder(
                            itemCount: _visible.length,
                            itemBuilder:
                                (context, index) =>
                                    _row(_visible[index], index),
                          )
                          : _buildSideBySide(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _merge(false),
                    icon: const Icon(Icons.undo),
                    label: const Text('Use Original'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _merge(true),
                    icon: const Icon(Icons.redo),
                    label: const Text('Use Revised'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _cloudSync.dispose();
    _aiExplanationService.dispose();
    super.dispose();
  }
}
