import '../models/diff_line.dart';

class DiffService {
  static final _wordTokens = RegExp(
    r'\s+|[.,!?;:/()\[\]{}]+|[^\s.,!?;:/()\[\]{}]+',
  );

  List<DiffLine> compare(String left, String right,
      {bool ignoreCase = false, bool ignoreWhitespace = false}) {
    final a = left.split('\n');
    final b = right.split('\n');
    String normalize(String value) {
      var result = value;
      if (ignoreWhitespace) result = result.replaceAll(RegExp(r'\s+'), '');
      if (ignoreCase) result = result.toLowerCase();
      return result;
    }

    final n = a.length;
    final m = b.length;
    final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        dp[i][j] = normalize(a[i]) == normalize(b[j])
            ? dp[i + 1][j + 1] + 1
            : (dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
      }
    }

    final result = <DiffLine>[];
    var i = 0;
    var j = 0;
    while (i < n || j < m) {
      if (i < n && j < m && normalize(a[i]) == normalize(b[j])) {
        result.add(DiffLine(
            kind: DiffKind.unchanged,
            text: b[j],
            originalLine: i + 1,
            revisedLine: j + 1));
        i++;
        j++;
      } else if (i < n && (j == m || dp[i + 1][j] >= dp[i][j + 1])) {
        result.add(
            DiffLine(kind: DiffKind.removed, text: a[i], originalLine: i + 1));
        i++;
      } else {
        result.add(
            DiffLine(kind: DiffKind.added, text: b[j], revisedLine: j + 1));
        j++;
      }
    }
    return result;
  }

  List<DiffSegment> compareWords(
    String left,
    String right, {
    bool ignoreCase = false,
    bool ignoreWhitespace = false,
  }) {
    final original =
        _wordTokens.allMatches(left).map((match) => match.group(0)!).toList();
    final revised =
        _wordTokens.allMatches(right).map((match) => match.group(0)!).toList();

    String normalize(String token) {
      var value = token;
      if (ignoreWhitespace && value.trim().isEmpty) value = ' ';
      if (ignoreWhitespace) value = value.replaceAll(RegExp(r'\s+'), '');
      if (ignoreCase) value = value.toLowerCase();
      return value;
    }

    final dp = List.generate(
      original.length + 1,
      (_) => List<int>.filled(revised.length + 1, 0),
    );
    for (var i = original.length - 1; i >= 0; i--) {
      for (var j = revised.length - 1; j >= 0; j--) {
        dp[i][j] = normalize(original[i]) == normalize(revised[j])
            ? dp[i + 1][j + 1] + 1
            : (dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
      }
    }

    final segments = <DiffSegment>[];
    var i = 0;
    var j = 0;
    while (i < original.length || j < revised.length) {
      if (i < original.length &&
          j < revised.length &&
          normalize(original[i]) == normalize(revised[j])) {
        segments.add(DiffSegment(
          kind: DiffKind.unchanged,
          originalText: original[i],
          revisedText: revised[j],
        ));
        i++;
        j++;
      } else if (i < original.length &&
          (j == revised.length || dp[i + 1][j] >= dp[i][j + 1])) {
        segments.add(DiffSegment(
          kind: DiffKind.removed,
          originalText: original[i],
          revisedText: '',
        ));
        i++;
      } else {
        segments.add(DiffSegment(
          kind: DiffKind.added,
          originalText: '',
          revisedText: revised[j],
        ));
        j++;
      }
    }
    return segments;
  }
}
