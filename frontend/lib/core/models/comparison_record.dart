class ComparisonRecord {
  const ComparisonRecord({
    this.id,
    required this.title,
    required this.originalText,
    required this.revisedText,
    required this.createdAt,
  });

  final int? id;
  final String title;
  final String originalText;
  final String revisedText;
  final DateTime createdAt;

  ComparisonRecord withId(int value) => ComparisonRecord(
    id: value, title: title, originalText: originalText, revisedText: revisedText, createdAt: createdAt,
  );
}
