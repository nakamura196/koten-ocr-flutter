import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';

/// Bridge to native image processing.
/// Tensor is written to a temp file to avoid method channel size limits.
class NativeImageProcessor {
  static const _channel =
      MethodChannel('com.nakamura196.koten_ocr/native_image');

  static Future<NativePreprocessResult> decodeAndPreprocessRTMDet(
      String filePath) async {
    final result = await _channel
        .invokeMapMethod<String, dynamic>('decodeAndPreprocessRTMDet', {
      'filePath': filePath,
    });
    return NativePreprocessResult.fromMap(result!);
  }

  static Future<NativePreprocessResult> decodeAndPreprocessDEIM(
      String filePath) async {
    final result = await _channel
        .invokeMapMethod<String, dynamic>('decodeAndPreprocessDEIM', {
      'filePath': filePath,
    });
    return NativePreprocessResult.fromMap(result!);
  }

  /// Resize an image file for display (cropping UI).
  /// Keeps original file intact; writes resized version to outputPath.
  static Future<void> resizeForDisplay(
      String filePath, String outputPath,
      {int maxDim = 2000}) async {
    await _channel.invokeMethod('resizeForDisplay', {
      'filePath': filePath,
      'outputPath': outputPath,
      'maxDim': maxDim,
    });
  }
}

class NativePreprocessResult {
  final int width;
  final int height;
  final Float32List tensor;

  NativePreprocessResult({
    required this.width,
    required this.height,
    required this.tensor,
  });

  factory NativePreprocessResult.fromMap(Map<String, dynamic> map) {
    // Read tensor from file
    final tensorPath = map['tensorPath'] as String;
    final tensorBytes = File(tensorPath).readAsBytesSync();
    // Clean up temp file
    File(tensorPath).deleteSync();

    return NativePreprocessResult(
      width: map['width'] as int,
      height: map['height'] as int,
      tensor: tensorBytes.buffer.asFloat32List(),
    );
  }
}
