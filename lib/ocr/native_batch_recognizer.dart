import 'dart:typed_data';
import 'package:flutter/services.dart';

/// Bridge to native Kotlin batch recognizer for parallel ONNX inference.
/// Sends full image + bounding boxes to native side, which handles
/// crop → preprocess → inference all in parallel.
class NativeBatchRecognizer {
  static const _channel =
      MethodChannel('com.nakamura196.koten_ocr/native_recognizer');

  /// Load a PARSeq ONNX model natively.
  static Future<void> loadModel({
    required String modelPath,
    required String charsetPath,
    required int width,
    required int height,
  }) async {
    await _channel.invokeMethod('loadModel', {
      'modelPath': modelPath,
      'charsetPath': charsetPath,
      'width': width,
      'height': height,
    });
  }

  /// Recognize text in multiple regions of an image in parallel.
  /// [rgbaPixels] - Full image as RGBA bytes.
  /// [imageWidth], [imageHeight] - Image dimensions.
  /// [boxes] - List of [x1, y1, x2, y2] bounding boxes.
  static Future<List<String>> recognizeRegions({
    required Uint8List rgbaPixels,
    required int imageWidth,
    required int imageHeight,
    required List<List<int>> boxes,
    int concurrency = 4,
  }) async {
    final result = await _channel.invokeMethod<List>('recognizeRegions', {
      'rgbaPixels': rgbaPixels,
      'imageWidth': imageWidth,
      'imageHeight': imageHeight,
      'boxes': boxes,
      'concurrency': concurrency,
    });

    return result?.cast<String>() ?? [];
  }

  /// Recognize from file path — avoids large data transfer over method channel.
  static Future<List<String>> recognizeRegionsFromFile({
    required String filePath,
    required List<List<int>> boxes,
    int concurrency = 4,
  }) async {
    final result =
        await _channel.invokeMethod<List>('recognizeRegionsFromFile', {
      'filePath': filePath,
      'boxes': boxes,
      'concurrency': concurrency,
    });
    return result?.cast<String>() ?? [];
  }

  /// Close the native recognizer and release resources.
  static Future<void> close() async {
    await _channel.invokeMethod('close');
  }
}
