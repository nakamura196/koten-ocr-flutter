import 'dart:typed_data';

import 'parseq_recognizer.dart';

/// Cascade PARSeq recognizer for NDLOCR-Lite mode.
///
/// Routes each detection to one of three recognizer models based on predCharCount,
/// with fallback to larger models when results are too long.
/// Port of the iOS CascadePARSEQRecognizer.
class CascadePARSeqRecognizer {
  final PARSeqRecognizer recognizer30; // 16x256, for predCharCount == 3
  final PARSeqRecognizer recognizer50; // 16x384, for predCharCount == 2
  final PARSeqRecognizer recognizer100; // 16x768, for everything else

  CascadePARSeqRecognizer({
    required this.recognizer30,
    required this.recognizer50,
    required this.recognizer100,
  });

  /// Recognize text from a cropped line image using the cascade strategy.
  Future<String> recognize(
      Uint8List rgbaPixels, int width, int height, double predCharCount) async {
    final charCount = predCharCount.round();

    if (charCount == 3) {
      // Try 30-char model first
      final result =
          await recognizer30.recognize(rgbaPixels, width, height);
      if (result.length >= 25) {
        // Too long, fall back to 50-char model
        return _recognizeWith50(rgbaPixels, width, height);
      }
      return result;
    } else if (charCount == 2) {
      return _recognizeWith50(rgbaPixels, width, height);
    } else {
      return _recognizeWith100(rgbaPixels, width, height);
    }
  }

  Future<String> _recognizeWith50(
      Uint8List rgbaPixels, int width, int height) async {
    final result = await recognizer50.recognize(rgbaPixels, width, height);
    if (result.length >= 45) {
      // Too long, fall back to 100-char model
      return _recognizeWith100(rgbaPixels, width, height);
    }
    return result;
  }

  Future<String> _recognizeWith100(
      Uint8List rgbaPixels, int width, int height) async {
    final result = await recognizer100.recognize(rgbaPixels, width, height);

    // If 100-char model returns 98+ chars AND image is wider than tall, split in half
    if (result.length >= 98 && width > height) {
      final halfWidth = width ~/ 2;

      // Extract left half
      final leftPixels = _cropRGBA(rgbaPixels, width, height, 0, 0, halfWidth, height);
      // Extract right half
      final rightWidth = width - halfWidth;
      final rightPixels =
          _cropRGBA(rgbaPixels, width, height, halfWidth, 0, rightWidth, height);

      final leftText =
          await recognizer100.recognize(leftPixels, halfWidth, height);
      final rightText =
          await recognizer100.recognize(rightPixels, rightWidth, height);
      return leftText + rightText;
    }

    return result;
  }

  /// Crop a region from RGBA pixel buffer.
  Uint8List _cropRGBA(Uint8List src, int srcW, int srcH, int cropX, int cropY,
      int cropW, int cropH) {
    final dst = Uint8List(cropW * cropH * 4);
    for (int y = 0; y < cropH; y++) {
      final srcRow = (cropY + y) * srcW * 4 + cropX * 4;
      final dstRow = y * cropW * 4;
      for (int x = 0; x < cropW * 4; x++) {
        dst[dstRow + x] = src[srcRow + x];
      }
    }
    return dst;
  }

  /// Close all sessions and release resources.
  Future<void> dispose() async {
    await recognizer30.dispose();
    await recognizer50.dispose();
    await recognizer100.dispose();
  }
}
