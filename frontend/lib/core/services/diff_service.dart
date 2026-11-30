import '../models/diff_line.dart';

class DiffService {
  List<DiffLine> compare(String left, String right, {bool ignoreCase = false, bool ignoreWhitespace = false}) {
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
        result.add(DiffLine(kind: DiffKind.unchanged, text: b[j], originalLine: i + 1, revisedLine: j + 1));
        i++; j++;
      } else if (i < n && (j == m || dp[i + 1][j] >= dp[i][j + 1])) {
        result.add(DiffLine(kind: DiffKind.removed, text: a[i], originalLine: i + 1));
        i++;
      } else {
        result.add(DiffLine(kind: DiffKind.added, text: b[j], revisedLine: j + 1));
        j++;
      }
    }
    return result;
  }
}
