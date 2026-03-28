/// Integration test for OCR pipeline.
/// Run with: flutter test test/ocr_integration_test.dart
///
/// This test loads ONNX models from assets/models/ and runs OCR
/// on sample images to verify the pipeline works.

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:koten_ocr/ocr/ocr_engine.dart';

void main() {
  final modelDir = '${Directory.current.path}/assets/models';

  group('OCR Engine Integration', () {
    late OCREngine engine;

    setUp(() {
      engine = OCREngine();
    });

    tearDown(() async {
      await engine.dispose();
    });

    test('Initialize koten mode', () async {
      await engine.initialize(modelDir, mode: OCRMode.koten);
      expect(engine.state, OCREngineState.ready);
      expect(engine.currentMode, OCRMode.koten);
    });

    test('Koten OCR on sample image', () async {
      await engine.initialize(modelDir, mode: OCRMode.koten);

      final imageFile = File('${Directory.current.path}/test/test_koten_sample.jpg');
      if (!imageFile.existsSync()) {
        print('Skipping: test_koten_sample.jpg not found');
        return;
      }

      final bytes = imageFile.readAsBytesSync();
      final image = img.decodeImage(bytes);
      expect(image, isNotNull);

      print('Koten image: ${image!.width}x${image.height}');
      final result = await engine.process(image);
      print('Koten detections: ${result.detections.length}');
      print('Koten text (first 200 chars): ${result.text.substring(0, result.text.length.clamp(0, 200))}');

      expect(result.detections, isNotEmpty);
      expect(result.text, isNotEmpty);
    });

    test('Initialize NDL mode', () async {
      await engine.initialize(modelDir, mode: OCRMode.ndl);
      expect(engine.state, OCREngineState.ready);
      expect(engine.currentMode, OCRMode.ndl);
    });

    test('NDL OCR on sample image', () async {
      await engine.initialize(modelDir, mode: OCRMode.ndl);

      final imageFile = File('${Directory.current.path}/test/test_ndl_sample.jpg');
      if (!imageFile.existsSync()) {
        print('Skipping: test_ndl_sample.jpg not found');
        return;
      }

      final bytes = imageFile.readAsBytesSync();
      final image = img.decodeImage(bytes);
      expect(image, isNotNull);

      print('NDL image: ${image!.width}x${image.height}');
      final result = await engine.process(image);
      print('NDL detections: ${result.detections.length}');
      print('NDL text (first 200 chars): ${result.text.substring(0, result.text.length.clamp(0, 200))}');

      expect(result.detections, isNotEmpty);
      expect(result.text, isNotEmpty);
    });

    test('Switch mode from koten to NDL', () async {
      await engine.initialize(modelDir, mode: OCRMode.koten);
      expect(engine.currentMode, OCRMode.koten);

      await engine.switchMode(OCRMode.ndl);
      expect(engine.currentMode, OCRMode.ndl);
    });
  });
}
