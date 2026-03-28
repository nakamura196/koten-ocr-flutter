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

  Future<String> setupModels() async {
    final tempDir = await getTemporaryDirectory();
    final modelsDir = Directory('${tempDir.path}/ocr_test_models');
    if (!await modelsDir.exists()) await modelsDir.create(recursive: true);
    for (final f in [
      'rtmdet-s-1280x1280.onnx', 'parseq-ndl-32x384-tiny-10.onnx',
      'NDLmoji.yaml', 'ndl.yaml',
    ]) {
      final file = File('${modelsDir.path}/$f');
      if (!await file.exists()) {
        final data = await rootBundle.load('assets/models/$f');
        await file.writeAsBytes(data.buffer.asUint8List());
      }
    }
    return modelsDir.path;
  }

  testWidgets('Dart getBytes() vs old getPixel() comparison',
      timeout: const Timeout(Duration(minutes: 10)), (tester) async {
    final modelDir = await setupModels();

    // Load image
    final rawBytes = (await rootBundle.load('assets/test_koten_sample.jpg'))
        .buffer.asUint8List();
    final image = img.decodeImage(rawBytes)!;
    // ignore: avoid_print
    print('Image: ${image.width}x${image.height}');

    // Test 1: New getBytes() approach
    var sw = Stopwatch()..start();
    final rgbaFast = image.getBytes(order: img.ChannelOrder.rgba);
    sw.stop();
    // ignore: avoid_print
    print('getBytes(rgba):  ${sw.elapsedMilliseconds}ms (${rgbaFast.length} bytes)');

    // Test 2: Old getPixel() approach for comparison
    sw = Stopwatch()..start();
    final rgbaSlow = Uint8List(image.width * image.height * 4);
    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);
        final idx = (y * image.width + x) * 4;
        rgbaSlow[idx] = pixel.r.toInt();
        rgbaSlow[idx + 1] = pixel.g.toInt();
        rgbaSlow[idx + 2] = pixel.b.toInt();
        rgbaSlow[idx + 3] = pixel.a.toInt();
      }
    }
    sw.stop();
    // ignore: avoid_print
    print('getPixel() loop: ${sw.elapsedMilliseconds}ms (${rgbaSlow.length} bytes)');

    // ignore: avoid_print
    print('Speedup: ${(sw.elapsedMilliseconds / 1).toStringAsFixed(0)}ms -> see above');

    // Test 3: Full pipeline with Dart-only (no native bridge)
    final engine = OCREngine();
    await engine.initialize(modelDir, mode: OCRMode.koten);

    // Measure Dart-only pipeline (uses getBytes now)
    final swPipeline = Stopwatch()..start();
    final result = await engine.process(image);
    swPipeline.stop();

    // ignore: avoid_print
    print('');
    // ignore: avoid_print
    print('=== FULL PIPELINE (Dart-only, getBytes fix) ===');
    // ignore: avoid_print
    print('Total: ${swPipeline.elapsedMilliseconds}ms');
    // ignore: avoid_print
    print('Detections: ${result.detections.length}');
    // ignore: avoid_print
    print('Previous (getPixel): ~73000ms');
    // ignore: avoid_print
    print('Previous (Kotlin bridge): ~27000ms');
    // ignore: avoid_print
    print('Text: ${result.text.substring(0, result.text.length.clamp(0, 150))}');
    // ignore: avoid_print
    print('================================================');

    await engine.dispose();
    expect(result.detections, isNotEmpty);
  });
}
