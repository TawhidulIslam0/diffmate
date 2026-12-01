enum DiffKind { unchanged, added, removed, modified }

class DiffLine {
  const DiffLine(
      {required this.kind,
      required this.text,
      this.originalLine,
      this.revisedLine});

  final DiffKind kind;
  final String text;
  final int? originalLine;
  final int? revisedLine;
}

class DiffSegment {
  const DiffSegment({
    required this.kind,
    required this.originalText,
    required this.revisedText,
  });

  final DiffKind kind;
  final String originalText;
  final String revisedText;
}
