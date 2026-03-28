import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:koten_ocr/ocr/ocr_engine.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late String modelDir;

  Future<String> setupModels() async {
    final tempDir = await getTemporaryDirectory();
    final modelsDir = Directory('${tempDir.path}/ocr_test_models');
    if (!await modelsDir.exists()) {
      await modelsDir.create(recursive: true);
    }

    final allFiles = [
      'rtmdet-s-1280x1280.onnx',
      'parseq-ndl-32x384-tiny-10.onnx',
      'NDLmoji.yaml',
      'ndl.yaml',
      'deim-s-1024x1024.onnx',
      'parseq-ndl-16x256-30-tiny-192epoch-tegaki3.onnx',
      'parseq-ndl-16x384-50-tiny-146epoch-tegaki2.onnx',
      'parseq-ndl-16x768-100-tiny-165epoch-tegaki2.onnx',
      'ndl-deim.yaml',
    ];

    for (final fileName in allFiles) {
      final file = File('${modelsDir.path}/$fileName');
      if (!await file.exists()) {
        try {
          final data = await rootBundle.load('assets/models/$fileName');
          await file.writeAsBytes(data.buffer.asUint8List());
          // ignore: avoid_print
          print('Copied: $fileName');
        } catch (e) {
          // ignore: avoid_print
          print('Could not copy $fileName: $e');
        }
      }
    }

    return modelsDir.path;
  }

  Future<img.Image?> loadTestImage(String assetPath) async {
    final data = await rootBundle.load(assetPath);
    return img.decodeImage(data.buffer.asUint8List());
  }

  testWidgets('Setup models', (tester) async {
    modelDir = await setupModels();
    // ignore: avoid_print
    print('Models dir: $modelDir');
    expect(modelDir, isNotEmpty);
  });

  testWidgets('Koten OCR test', (tester) async {
    modelDir = await setupModels();

    final engine = OCREngine();
    try {
      // ignore: avoid_print
      print('=== KOTEN OCR TEST ===');
      // ignore: avoid_print
      print('Initializing koten mode...');
      await engine.initialize(modelDir, mode: OCRMode.koten);
      expect(engine.state, OCREngineState.ready);
      // ignore: avoid_print
      print('Engine ready!');

      final image = await loadTestImage('assets/test_koten_sample.jpg');
      expect(image, isNotNull);
      // ignore: avoid_print
      print('Image loaded: ${image!.width}x${image.height}');

      final result = await engine.process(image);
      // ignore: avoid_print
      print('Detections: ${result.detections.length}');
      // ignore: avoid_print
      print('Text: ${result.text.substring(0, result.text.length.clamp(0, 300))}');

      expect(result.detections, isNotEmpty);
      expect(result.text, isNotEmpty);
      // ignore: avoid_print
      print('=== KOTEN OCR PASSED ===');
    } finally {
      await engine.dispose();
    }
  });

  testWidgets('NDL OCR test', (tester) async {
    modelDir = await setupModels();

    final engine = OCREngine();
    try {
      // ignore: avoid_print
      print('=== NDL OCR TEST ===');
      // ignore: avoid_print
      print('Initializing NDL mode...');
      await engine.initialize(modelDir, mode: OCRMode.ndl);
      expect(engine.state, OCREngineState.ready);
      // ignore: avoid_print
      print('Engine ready!');

      final image = await loadTestImage('assets/test_ndl_sample.jpg');
      expect(image, isNotNull);
      // ignore: avoid_print
      print('Image loaded: ${image!.width}x${image.height}');

      final result = await engine.process(image);
      // ignore: avoid_print
      print('Detections: ${result.detections.length}');
      // ignore: avoid_print
      print('Text: ${result.text.substring(0, result.text.length.clamp(0, 300))}');

      expect(result.detections, isNotEmpty);
      expect(result.text, isNotEmpty);
      // ignore: avoid_print
      print('=== NDL OCR PASSED ===');
    } finally {
      await engine.dispose();
    }
  });
}
