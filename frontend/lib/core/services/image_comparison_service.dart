import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

class ImageComparisonException implements Exception {
  const ImageComparisonException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ImageComparisonResult {
  const ImageComparisonResult({
    required this.differencePng,
    required this.width,
    required this.height,
    required this.originalWidth,
    required this.originalHeight,
    required this.changedWidth,
    required this.changedHeight,
    required this.changedPixels,
    required this.totalPixels,
  });

  final Uint8List differencePng;
  final int width;
  final int height;
  final int originalWidth;
  final int originalHeight;
  final int changedWidth;
  final int changedHeight;
  final int changedPixels;
  final int totalPixels;

  double get changedPercent =>
      totalPixels == 0 ? 0 : changedPixels / totalPixels;
}

class ImageComparisonService {
  static const maxInputBytes = 30 * 1024 * 1024;
  static const _maxPixels = 8000000;

  Future<ImageComparisonResult> compare(
    Uint8List originalBytes,
    Uint8List changedBytes,
  ) async {
    if (originalBytes.length > maxInputBytes ||
        changedBytes.length > maxInputBytes) {
      throw const ImageComparisonException(
        'Each image must be smaller than 30 MB.',
      );
    }

    try {
      return await Isolate.run(
        () => _compareImageBytes(originalBytes, changedBytes, _maxPixels),
      );
    } on ImageComparisonException {
      rethrow;
    } catch (error) {
      throw ImageComparisonException('Could not compare images: $error');
    }
  }
}

ImageComparisonResult _compareImageBytes(
  Uint8List originalBytes,
  Uint8List changedBytes,
  int maxPixels,
) {
  final original = _decode(originalBytes, 'Original', maxPixels);
  final changed = _decode(changedBytes, 'Changed', maxPixels);
  final width = original.width > changed.width ? original.width : changed.width;
  final height =
      original.height > changed.height ? original.height : changed.height;
  final totalPixels = width * height;
  if (totalPixels > maxPixels) {
    throw ImageComparisonException(
      'The combined comparison area exceeds $maxPixels pixels.',
    );
  }

  final difference = img.Image(width: width, height: height, numChannels: 3);
  var changedPixels = 0;
  var beforePixel = original.getPixel(0, 0);
  var afterPixel = changed.getPixel(0, 0);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final inOriginal = x < original.width && y < original.height;
      final inChanged = x < changed.width && y < changed.height;
      if (!inOriginal || !inChanged) {
        changedPixels++;
        difference.setPixelRgb(x, y, 255, 0, 180);
        continue;
      }

      beforePixel = original.getPixel(x, y, beforePixel);
      afterPixel = changed.getPixel(x, y, afterPixel);
      final differs =
          beforePixel.r != afterPixel.r ||
          beforePixel.g != afterPixel.g ||
          beforePixel.b != afterPixel.b ||
          beforePixel.a != afterPixel.a;
      if (differs) {
        changedPixels++;
        difference.setPixelRgb(x, y, 255, 0, 180);
      } else {
        final gray = (beforePixel.r + beforePixel.g + beforePixel.b) / 3;
        difference.setPixelRgb(x, y, gray, gray, gray);
      }
    }
  }

  return ImageComparisonResult(
    differencePng: img.encodePng(difference),
    width: width,
    height: height,
    originalWidth: original.width,
    originalHeight: original.height,
    changedWidth: changed.width,
    changedHeight: changed.height,
    changedPixels: changedPixels,
    totalPixels: totalPixels,
  );
}

img.Image _decode(Uint8List bytes, String label, int maxPixels) {
  try {
    final decoder = img.findDecoderForData(bytes);
    final info = decoder?.startDecode(bytes);
    if (decoder == null || info == null) {
      throw ImageComparisonException(
        '$label image is invalid or uses an unsupported format. '
        'Use PNG, JPEG, or WebP.',
      );
    }
    if (info.width * info.height > maxPixels) {
      throw ImageComparisonException(
        '$label image exceeds the $maxPixels-pixel limit.',
      );
    }
    final image = decoder.decodeFrame(0);
    if (image == null) {
      throw ImageComparisonException('Could not decode the $label image.');
    }
    return image;
  } on ImageComparisonException {
    rethrow;
  } catch (error) {
    throw ImageComparisonException(
      '$label image is invalid or unsupported: $error',
    );
  }
}
