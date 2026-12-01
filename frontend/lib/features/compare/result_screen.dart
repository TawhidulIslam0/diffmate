import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/models/diff_line.dart';
import '../../core/models/comparison_record.dart';
import '../../core/services/local_database.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen(
      {super.key,
      required this.original,
      required this.revised,
      required this.lines,
      required this.ignoreCase,
      required this.ignoreWhitespace,
      this.saveToHistory = true});
  final String original, revised;
  final List<DiffLine> lines;
  final bool ignoreCase, ignoreWhitespace;
  final bool saveToHistory;
  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _unified = true;
  bool _hideUnchanged = false;

  @override
  void initState() {
    super.initState();
    if (widget.saveToHistory) _saveToHistory();
  }

  List<DiffLine> get _visible => _hideUnchanged
      ? widget.lines.where((line) => line.kind != DiffKind.unchanged).toList()
      : widget.lines;
  int get _added =>
      widget.lines.where((line) => line.kind == DiffKind.added).length;
  int get _removed =>
      widget.lines.where((line) => line.kind == DiffKind.removed).length;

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

  String _plain() => _visible.map((line) {
        final prefix = line.kind == DiffKind.added
            ? '+ '
            : line.kind == DiffKind.removed
                ? '- '
                : '  ';
        return '$prefix${line.text}';
      }).join('\n');

  Future<void> _saveToHistory() async {
    final now = DateTime.now();
    final title = 'Comparison ${now.toLocal().toString().substring(0, 16)}';
    try {
      await LocalDatabase.instance.save(ComparisonRecord(
        title: title,
        originalText: widget.original,
        revisedText: widget.revised,
        createdAt: now,
      ));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save to local history: $error')),
        );
      }
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _plain()));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Comparison copied')));
    }
  }

  Future<void> _merge(bool useRevised) async {
    final merged = useRevised ? widget.revised : widget.original;
    await Clipboard.setData(ClipboardData(text: merged));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              '${useRevised ? 'Revised' : 'Original'} text copied as merged result')));
    }
  }

  Widget _row(DiffLine line, int index) => Container(
        color: _color(line.kind, context),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 24,
              child: Text(
                  line.kind == DiffKind.added
                      ? '+'
                      : line.kind == DiffKind.removed
                          ? '−'
                          : ' ',
                  style: const TextStyle(fontFamily: 'monospace'))),
          Expanded(
              child: SelectableText(line.text.isEmpty ? ' ' : line.text,
                  style: const TextStyle(
                      fontFamily: 'monospace', fontSize: 12.5))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(title: const Text('Comparison results'), actions: [
          IconButton(
              onPressed: _copy, tooltip: 'Copy', icon: const Icon(Icons.copy)),
          IconButton(
              onPressed: () =>
                  Share.share(_plain(), subject: 'DiffMate comparison'),
              tooltip: 'Share',
              icon: const Icon(Icons.share)),
        ]),
        body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Row(children: [
                Expanded(
                    child: Text('$_added added  ·  $_removed removed',
                        style: const TextStyle(fontWeight: FontWeight.w600))),
                Switch(
                    value: _hideUnchanged,
                    onChanged: (v) => setState(() => _hideUnchanged = v)),
                const Text('Hide same')
              ]),
              SegmentedButton<bool>(segments: const [
                ButtonSegment(value: true, label: Text('Unified')),
                ButtonSegment(value: false, label: Text('Side-by-side'))
              ], selected: {
                _unified
              }, onSelectionChanged: (v) => setState(() => _unified = v.first)),
              const SizedBox(height: 8),
              Expanded(
                  child: _unified
                      ? ListView.builder(
                          itemCount: _visible.length,
                          itemBuilder: (context, index) =>
                              _row(_visible[index], index))
                      : Row(children: [
                          Expanded(
                              child: ListView(
                                  children: widget.original
                                      .split('\n')
                                      .map((t) => Container(
                                          padding: const EdgeInsets.all(6),
                                          child: SelectableText(t,
                                              style: const TextStyle(
                                                  fontFamily: 'monospace',
                                                  fontSize: 12))))
                                      .toList())),
                          const VerticalDivider(),
                          Expanded(
                              child: ListView(
                                  children: widget.revised
                                      .split('\n')
                                      .map((t) => Container(
                                          padding: const EdgeInsets.all(6),
                                          child: SelectableText(t,
                                              style: const TextStyle(
                                                  fontFamily: 'monospace',
                                                  fontSize: 12))))
                                      .toList()))
                        ])),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _merge(false),
                      icon: const Icon(Icons.merge),
                      label: const Text('Use Original'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _merge(true),
                      icon: const Icon(Icons.merge),
                      label: const Text('Use Revised'),
                    ),
                  ),
                ],
              ),
            ])));
  }
}
