import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:diffmate/core/services/ocr_comparison_service.dart';

void main() {
  test('recognizes image input and forwards the selected OCR script', () async {
    var receivedScript = TextRecognitionScript.latin;
    final service = OcrComparisonService(
      imageProcessor: (bytes, name, script) async {
        receivedScript = script;
        return '  recognized image text  ';
      },
    );

    final text = await service.extractText(
      Uint8List.fromList([1]),
      'photo.PNG',
      script: TextRecognitionScript.japanese,
    );

    expect(text, 'recognized image text');
    expect(receivedScript, TextRecognitionScript.japanese);
  });

  test('routes PDF input through the PDF OCR extractor', () async {
    var receivedScript = TextRecognitionScript.latin;
    final service = OcrComparisonService(
      pdfTextExtractor: (bytes, name, script) async {
        receivedScript = script;
        return 'Page 1\nrecognized scanned page';
      },
    );

    final text = await service.extractText(
      Uint8List.fromList([1]),
      'scan.PDF',
      script: TextRecognitionScript.chinese,
    );

    expect(text, 'Page 1\nrecognized scanned page');
    expect(receivedScript, TextRecognitionScript.chinese);
  });

  test('rejects unsupported files and empty OCR results', () async {
    final service = OcrComparisonService(
      imageProcessor: (bytes, name, script) async => '',
    );

    await expectLater(
      service.extractText(Uint8List.fromList([1]), 'document.docx'),
      throwsA(isA<OcrComparisonException>()),
    );
    await expectLater(
      service.extractText(Uint8List.fromList([1]), 'photo.jpg'),
      throwsA(
        isA<OcrComparisonException>().having(
          (error) => error.message,
          'message',
          contains('No text could be recognized'),
        ),
      ),
    );
  });
}
