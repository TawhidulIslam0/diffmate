import 'dart:typed_data';

import 'package:diffmate/core/services/image_comparison_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  final service = ImageComparisonService();

  test('reports unchanged pixels and highlights exact pixel changes', () async {
    final original = _png([
      [
        const [255, 255, 255],
        const [0, 0, 0],
      ],
    ]);
    final changed = _png([
      [
        const [255, 255, 255],
        const [255, 0, 0],
      ],
    ]);

    final result = await service.compare(original, changed);
    final difference = img.decodePng(result.differencePng)!;

    expect(result.width, 2);
    expect(result.height, 1);
    expect(result.changedPixels, 1);
    expect(result.totalPixels, 2);
    expect(result.changedPercent, 0.5);
    expect(difference.getPixel(0, 0).r, 255);
    expect(difference.getPixel(1, 0).r, 255);
    expect(difference.getPixel(1, 0).g, 0);
    expect(difference.getPixel(1, 0).b, 180);
  });

  test('returns zero changes for identical images', () async {
    final image = _png([
      [
        const [25, 50, 75],
        const [100, 125, 150],
      ],
    ]);

    final result = await service.compare(image, image);

    expect(result.changedPixels, 0);
    expect(result.changedPercent, 0);
  });

  test('counts pixels outside a smaller image as changes', () async {
    final original = _png([
      [
        const [0, 0, 0],
        const [0, 0, 0],
      ],
    ]);
    final changed = _png([
      [
        const [0, 0, 0],
      ],
    ]);

    final result = await service.compare(original, changed);

    expect(result.originalWidth, 2);
    expect(result.changedWidth, 1);
    expect(result.width, 2);
    expect(result.changedPixels, 1);
  });

  test('rejects invalid image bytes with a useful error', () async {
    await expectLater(
      service.compare(Uint8List.fromList([1, 2, 3]), Uint8List.fromList([4])),
      throwsA(
        isA<ImageComparisonException>().having(
          (error) => error.message,
          'message',
          contains('Original image is invalid'),
        ),
      ),
    );
  });
}

Uint8List _png(List<List<List<int>>> pixels) {
  final height = pixels.length;
  final width = pixels.first.length;
  final image = img.Image(width: width, height: height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final pixel = pixels[y][x];
      image.setPixelRgb(x, y, pixel[0], pixel[1], pixel[2]);
    }
  }
  return img.encodePng(image);
}
