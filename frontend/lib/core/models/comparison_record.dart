import 'dart:math';

class ComparisonRecord {
  ComparisonRecord({
    this.id,
    String? clientId,
    required this.title,
    required this.originalText,
    required this.revisedText,
    required this.createdAt,
    this.cloudUserId,
    this.isDeleted = false,
  }) : clientId = clientId ?? createClientId();

  final int? id;
  final String clientId;
  final String title;
  final String originalText;
  final String revisedText;
  final DateTime createdAt;
  final String? cloudUserId;
  final bool isDeleted;

  ComparisonRecord withId(int value) => ComparisonRecord(
    id: value,
    clientId: clientId,
    title: title,
    originalText: originalText,
    revisedText: revisedText,
    createdAt: createdAt,
    cloudUserId: cloudUserId,
    isDeleted: isDeleted,
  );

  static String createClientId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0'));
    final value = hex.join();
    return '${value.substring(0, 8)}-${value.substring(8, 12)}-'
        '${value.substring(12, 16)}-${value.substring(16, 20)}-'
        '${value.substring(20)}';
  }
}
