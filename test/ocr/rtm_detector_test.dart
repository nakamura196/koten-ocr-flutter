import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:koten_ocr/ocr/rtm_detector.dart';

void main() {
  group('RTMDetector.preprocess', () {
    late RTMDetector detector;

    setUp(() {
      detector = RTMDetector();
    });

    test('output tensor has correct length', () {
      // 2x2 red RGBA image
      final pixels = Uint8List.fromList([
        255, 0, 0, 255, //
        255, 0, 0, 255, //
        255, 0, 0, 255, //
        255, 0, 0, 255, //
      ]);
      final tensor = detector.preprocess(pixels, 2, 2);
      // 3 channels * 1024 * 1024
      expect(tensor.length, 3 * 1024 * 1024);
    });

    test('square image uses full area without padding', () {
      // 4x4 white RGBA image
      final pixels = Uint8List(4 * 4 * 4);
      for (int i = 0; i < pixels.length; i += 4) {
        pixels[i] = 200;
        pixels[i + 1] = 200;
        pixels[i + 2] = 200;
        pixels[i + 3] = 255;
      }
      final tensor = detector.preprocess(pixels, 4, 4);

      // Check that pixel at (0,0) is normalized, not padding
      // R channel: (200 - 123.675) / 58.395 ≈ 1.307
      final r00 = tensor[0]; // channel 0, pixel (0,0)
      expect(r00, closeTo((200 - 123.675) / 58.395, 0.01));
    });

    test('landscape image has right-side padding', () {
      // 4x2 image → letterbox to 1024x1024
      // maxWH=4, drawW=1024, drawH=512
      final pixels = Uint8List(4 * 2 * 4);
      for (int i = 0; i < pixels.length; i += 4) {
        pixels[i] = 128;
        pixels[i + 1] = 128;
        pixels[i + 2] = 128;
        pixels[i + 3] = 255;
      }
      final tensor = detector.preprocess(pixels, 4, 2);

      // Pixel in padding area (y=600, x=0) should be black padding
      // Padding value for R: (-123.675) / 58.395
      final padIdx = 600 * 1024 + 0; // R channel
      expect(tensor[padIdx], closeTo(-123.675 / 58.395, 0.01));
    });

    test('portrait image has bottom padding', () {
      // 2x4 image → maxWH=4, drawW=512, drawH=1024
      final pixels = Uint8List(2 * 4 * 4);
      for (int i = 0; i < pixels.length; i += 4) {
        pixels[i] = 100;
        pixels[i + 1] = 100;
        pixels[i + 2] = 100;
        pixels[i + 3] = 255;
      }
      final tensor = detector.preprocess(pixels, 2, 4);

      // Pixel (0, 600) is in padding (x=600 > drawW=512)
      final padIdx = 0 * 1024 + 600; // R channel, y=0, x=600
      expect(tensor[padIdx], closeTo(-123.675 / 58.395, 0.01));
    });

    test('black image produces expected normalized values', () {
      final pixels = Uint8List(2 * 2 * 4); // all zeros
      final tensor = detector.preprocess(pixels, 2, 2);

      // Black pixel: (0 - mean) / std for each channel
      // R: -123.675/58.395, G: -116.28/57.12, B: -103.53/57.375
      final pixelCount = 1024 * 1024;
      final r00 = tensor[0];
      final g00 = tensor[pixelCount];
      final b00 = tensor[2 * pixelCount];

      expect(r00, closeTo(-123.675 / 58.395, 0.01));
      expect(g00, closeTo(-116.28 / 57.12, 0.01));
      expect(b00, closeTo(-103.53 / 57.375, 0.01));
    });
  });
}
