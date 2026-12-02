import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

typedef OcrImageProcessor =
    Future<String> Function(
      Uint8List bytes,
      String name,
      TextRecognitionScript script,
    );
typedef OcrPdfTextExtractor =
    Future<String> Function(
      Uint8List bytes,
      String name,
      TextRecognitionScript script,
    );

class OcrComparisonException implements Exception {
  const OcrComparisonException(this.message);

  final String message;

  @override
  String toString() => message;
}

class OcrComparisonService {
  OcrComparisonService({
    OcrImageProcessor? imageProcessor,
    OcrPdfTextExtractor? pdfTextExtractor,
  }) : _imageProcessor = imageProcessor ?? _recognizeImage,
       _pdfTextExtractor = pdfTextExtractor;

  static const maxFileBytes = 30 * 1024 * 1024;
  static const _maxImagePixels = 8000000;
  static const _maxPdfPages = 50;

  final OcrImageProcessor _imageProcessor;
  final OcrPdfTextExtractor? _pdfTextExtractor;

  Future<String> extractText(
    Uint8List bytes,
    String name, {
    TextRecognitionScript script = TextRecognitionScript.latin,
  }) async {
    if (bytes.length > maxFileBytes) {
      throw const OcrComparisonException(
        'Each file must be smaller than 30 MB.',
      );
    }

    final extension = name.split('.').last.toLowerCase();
    if (extension == 'pdf') {
      final text = await (_pdfTextExtractor ?? _extractPdfText)(
        bytes,
        name,
        script,
      );
      return _requireRecognizedText(text, name);
    }

    if (!const {'png', 'jpg', 'jpeg', 'webp'}.contains(extension)) {
      throw const OcrComparisonException(
        'Choose a PNG, JPEG, WebP, or PDF file for OCR comparison.',
      );
    }

    final text = await _imageProcessor(bytes, name, script);
    return _requireRecognizedText(text, name);
  }

  static String _requireRecognizedText(String text, String name) {
    if (text.trim().isEmpty) {
      throw OcrComparisonException(
        'No text could be recognized in "$name". Try a clearer image or a '
        'different OCR script.',
      );
    }
    return text.trim();
  }

  static Future<String> _recognizeImage(
    Uint8List bytes,
    String name,
    TextRecognitionScript script,
  ) async {
    final decoder = img.findDecoderForData(bytes);
    final imageInfo = decoder?.startDecode(bytes);
    if (decoder == null || imageInfo == null) {
      throw OcrComparisonException(
        '"$name" is not a readable PNG, JPEG, or WebP image.',
      );
    }
    if (imageInfo.width * imageInfo.height > _maxImagePixels) {
      throw OcrComparisonException(
        '"$name" exceeds the $_maxImagePixels-pixel OCR limit.',
      );
    }

    final recognizer = TextRecognizer(script: script);
    Directory? temporaryDirectory;
    try {
      final cacheDirectory = await getTemporaryDirectory();
      temporaryDirectory = await cacheDirectory.createTemp('diffmate_ocr_');
      final extension = name.split('.').last.toLowerCase();
      final imageFile = File(
        '${temporaryDirectory.path}${Platform.pathSeparator}input.$extension',
      );
      await imageFile.writeAsBytes(bytes, flush: true);
      final result = await recognizer.processImage(
        InputImage.fromFilePath(imageFile.path),
      );
      return result.text;
    } catch (error) {
      if (error is OcrComparisonException) rethrow;
      throw OcrComparisonException('OCR failed for "$name": $error');
    } finally {
      await recognizer.close();
      if (temporaryDirectory != null && await temporaryDirectory.exists()) {
        await temporaryDirectory.delete(recursive: true);
      }
    }
  }

  Future<String> _extractPdfText(
    Uint8List bytes,
    String name,
    TextRecognitionScript script,
  ) async {
    late final PdfDocument document;
    try {
      document = await PdfDocument.openData(bytes, sourceName: name);
    } catch (error) {
      throw OcrComparisonException(
        'Could not open "$name". It may be password-protected or damaged. '
        'Details: $error',
      );
    }

    try {
      if (document.pages.length > _maxPdfPages) {
        throw const OcrComparisonException(
          'This PDF has too many pages for OCR. The limit is 50 pages.',
        );
      }

      final pageTexts = <String>[];
      for (final page in document.pages) {
        if (!page.width.isFinite ||
            !page.height.isFinite ||
            page.width <= 0 ||
            page.height <= 0) {
          throw OcrComparisonException(
            'Could not read the size of page ${page.pageNumber} in "$name".',
          );
        }
        final longestSide = page.width > page.height ? page.width : page.height;
        final scale = math.min(
          2.0,
          math.min(
            2048 / longestSide,
            math.sqrt(_maxImagePixels / (page.width * page.height)),
          ),
        );
        final width = (page.width * scale).round();
        final height = (page.height * scale).round();
        if (width <= 0 || height <= 0 || width * height > _maxImagePixels) {
          throw OcrComparisonException(
            'Page ${page.pageNumber} in "$name" is too large to OCR.',
          );
        }
        final rendered = await page.render(
          fullWidth: width.toDouble(),
          fullHeight: height.toDouble(),
        );
        if (rendered == null) {
          throw OcrComparisonException(
            'Could not render page ${page.pageNumber} in "$name" for OCR.',
          );
        }

        late final Uint8List pagePng;
        try {
          final raster = img.Image.fromBytes(
            width: rendered.width,
            height: rendered.height,
            bytes: rendered.pixels.buffer,
            bytesOffset: rendered.pixels.offsetInBytes,
            numChannels: 4,
            order:
                rendered.format == ui.PixelFormat.rgba8888
                    ? img.ChannelOrder.rgba
                    : img.ChannelOrder.bgra,
          );
          pagePng = img.encodePng(raster);
        } finally {
          rendered.dispose();
        }

        final text =
            (await _imageProcessor(
              pagePng,
              '$name page ${page.pageNumber}.png',
              script,
            )).trim();
        if (text.isNotEmpty) {
          pageTexts.add('Page ${page.pageNumber}\n$text');
        }
      }
      return _requireRecognizedText(pageTexts.join('\n\n'), name);
    } on OcrComparisonException {
      rethrow;
    } catch (error) {
      throw OcrComparisonException('Could not render "$name" for OCR: $error');
    } finally {
      await document.dispose();
    }
  }
}
