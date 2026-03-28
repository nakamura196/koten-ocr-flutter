import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

/// PARSeq text recognizer for classical Japanese characters.
///
/// Port of the iOS PARSEQRecognizer. Uses a 384x32 input ONNX model
/// with greedy decoding over the NDLmoji character set (7141 chars).
class PARSeqRecognizer {
  OrtSession? _session;
  List<String> _charList = [];
  final int inputWidth;
  final int inputHeight;

  PARSeqRecognizer({this.inputWidth = 384, this.inputHeight = 32});

  /// Load the ONNX model and character set.
  ///
  /// [modelPath] - Path to the PARSeq ONNX model file.
  /// [charsetPath] - Path to the NDLmoji.yaml charset file.
  Future<void> loadModel(String modelPath, String charsetPath) async {
    final ort = OnnxRuntime();
    _session = await ort.createSession(modelPath);
    _charList = _loadCharset(charsetPath);
  }

  /// Load model from Flutter asset and charset from file path.
  Future<void> loadModelFromAsset(
      String assetPath, String charsetPath) async {
    final ort = OnnxRuntime();
    _session = await ort.createSessionFromAsset(assetPath);
    _charList = _loadCharset(charsetPath);
  }

  /// Recognize text in the given RGBA pixel buffer.
  ///
  /// [rgbaPixels] - Raw RGBA pixel data (4 bytes per pixel).
  /// [width] - Width of the source image.
  /// [height] - Height of the source image.
  ///
  /// Returns recognized text as a String.
  Future<String> recognize(Uint8List rgbaPixels, int width, int height) async {
    if (_session == null) {
      throw StateError('Model not loaded. Call loadModel() first.');
    }

    // Preprocess
    final tensorData = preprocess(rgbaPixels, width, height);

    // Create input tensor [1, 3, 32, 384]
    final inputTensor = await OrtValue.fromList(
      tensorData.toList(),
      [1, 3, inputHeight, inputWidth],
    );

    try {
      // Run inference
      final inputName = _session!.inputNames[0];
      final results = await _session!.run({inputName: inputTensor});

      // Postprocess
      return await _postprocess(results);
    } finally {
      inputTensor.dispose();
    }
  }

  /// Preprocess RGBA pixels into a normalized NCHW Float32 tensor.
  ///
  /// - If height > width (vertical text), rotate 90 degrees CCW.
  /// - Resize to 384x32.
  /// - Normalize to [-1, 1]: pixel / 127.5 - 1.0.
  /// - NCHW layout, RGB channel order.
  Float32List preprocess(Uint8List rgbaPixels, int width, int height) {
    var pixels = rgbaPixels;
    var w = width;
    var h = height;

    // Rotate if image is taller than wide (vertical text)
    if (h > w) {
      final rotated = _rotatePixels90CCW(pixels, w, h);
      pixels = rotated.pixels;
      w = rotated.width;
      h = rotated.height;
    }

    // Resize to inputWidth x inputHeight (384 x 32)
    final resized = _resizeRGBA(pixels, w, h, inputWidth, inputHeight);

    // Normalize to [-1, 1] and convert to NCHW
    final pixelCount = inputWidth * inputHeight;
    final tensor = Float32List(3 * pixelCount);

    for (int y = 0; y < inputHeight; y++) {
      for (int x = 0; x < inputWidth; x++) {
        final pixelIdx = (y * inputWidth + x) * 4;
        final tensorBase = y * inputWidth + x;
        for (int c = 0; c < 3; c++) {
          final value = resized[pixelIdx + c].toDouble();
          tensor[c * pixelCount + tensorBase] = value / 127.5 - 1.0;
        }
      }
    }

    return tensor;
  }

  // ---------------------------------------------------------------------------
  // Charset Loading
  // ---------------------------------------------------------------------------

  /// Parse the NDLmoji.yaml file to extract the charset_train value.
  ///
  /// Handles escape sequences within the quoted string.
  List<String> _loadCharset(String yamlPath) {
    final content = File(yamlPath).readAsStringSync();

    // Find "charset_train:" key
    final keyIndex = content.indexOf('charset_train:');
    if (keyIndex < 0) {
      throw FormatException('charset_train not found in YAML: $yamlPath');
    }

    final afterKey = content.substring(keyIndex + 'charset_train:'.length);

    // Find first quote
    final firstQuote = afterKey.indexOf('"');
    if (firstQuote < 0) {
      throw FormatException('charset_train value not quoted in: $yamlPath');
    }

    final afterFirstQuote = afterKey.substring(firstQuote + 1);

    // Parse the quoted string with escape handling
    final result = StringBuffer();
    var escaped = false;
    for (int i = 0; i < afterFirstQuote.length; i++) {
      final char = afterFirstQuote[i];
      if (escaped) {
        switch (char) {
          case '"':
            result.write('"');
            break;
          case '\\':
            result.write('\\');
            break;
          case 'n':
            result.write('\n');
            break;
          case 't':
            result.write('\t');
            break;
          default:
            result.write(char);
            break;
        }
        escaped = false;
      } else if (char == '\\') {
        escaped = true;
      } else if (char == '"') {
        break;
      } else {
        result.write(char);
      }
    }

    // Convert string to list of characters (Unicode-aware)
    return result.toString().characters.toList();
  }

  // ---------------------------------------------------------------------------
  // Rotation (counterclockwise 90 degrees)
  // ---------------------------------------------------------------------------

  ({Uint8List pixels, int width, int height}) _rotatePixels90CCW(
      Uint8List pixels, int width, int height) {
    final newWidth = height;
    final newHeight = width;
    final rotated = Uint8List(newWidth * newHeight * 4);

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final srcIdx = (y * width + x) * 4;
        final newX = y;
        final newY = width - 1 - x;
        final dstIdx = (newY * newWidth + newX) * 4;
        rotated[dstIdx] = pixels[srcIdx];
        rotated[dstIdx + 1] = pixels[srcIdx + 1];
        rotated[dstIdx + 2] = pixels[srcIdx + 2];
        rotated[dstIdx + 3] = pixels[srcIdx + 3];
      }
    }

    return (pixels: rotated, width: newWidth, height: newHeight);
  }

  // ---------------------------------------------------------------------------
  // Bilinear Resize
  // ---------------------------------------------------------------------------

  Uint8List _resizeRGBA(
      Uint8List src, int srcW, int srcH, int dstW, int dstH) {
    final dst = Uint8List(dstW * dstH * 4);
    final xRatio = (srcW - 1).toDouble() / max(1, dstW - 1);
    final yRatio = (srcH - 1).toDouble() / max(1, dstH - 1);

    for (int y = 0; y < dstH; y++) {
      final srcY = y * yRatio;
      final y0 = srcY.floor().clamp(0, srcH - 1);
      final y1 = (y0 + 1).clamp(0, srcH - 1);
      final fy = srcY - y0;

      for (int x = 0; x < dstW; x++) {
        final srcX = x * xRatio;
        final x0 = srcX.floor().clamp(0, srcW - 1);
        final x1 = (x0 + 1).clamp(0, srcW - 1);
        final fx = srcX - x0;

        final dstIdx = (y * dstW + x) * 4;
        final idx00 = (y0 * srcW + x0) * 4;
        final idx10 = (y0 * srcW + x1) * 4;
        final idx01 = (y1 * srcW + x0) * 4;
        final idx11 = (y1 * srcW + x1) * 4;

        for (int c = 0; c < 4; c++) {
          final v00 = src[idx00 + c].toDouble();
          final v10 = src[idx10 + c].toDouble();
          final v01 = src[idx01 + c].toDouble();
          final v11 = src[idx11 + c].toDouble();

          final top = v00 + (v10 - v00) * fx;
          final bottom = v01 + (v11 - v01) * fx;
          final value = top + (bottom - top) * fy;

          dst[dstIdx + c] = value.round().clamp(0, 255);
        }
      }
    }
    return dst;
  }

  // ---------------------------------------------------------------------------
  // Postprocessing
  // ---------------------------------------------------------------------------

  /// Greedy decode the model output.
  ///
  /// Output shape: [1, seqLen, vocabSize]
  /// - Index 0 = EOS token -> stop decoding
  /// - charList[maxIdx - 1] maps index to character
  Future<String> _postprocess(Map<String, OrtValue> outputs) async {
    final outputName = _session!.outputNames[0];
    final outputValue = outputs[outputName];
    if (outputValue == null) return '';

    try {
      // Use the shape from OrtValue directly
      final shape = outputValue.shape;

      final flatList = await outputValue.asFlattenedList();
      final floats =
          flatList.map((e) => (e as num).toDouble()).toList();

      if (shape.length != 3) {
        // Fallback: try to infer shape
        return _greedyDecode(floats, _charList.length + 1);
      }

      final seqLen = shape[1];
      final vocabSize = shape[2];

      return _greedyDecodeWithShape(floats, seqLen, vocabSize);
    } finally {
      outputValue.dispose();
    }
  }

  /// Greedy decode with known shape.
  String _greedyDecodeWithShape(
      List<double> floats, int seqLen, int vocabSize) {
    final result = StringBuffer();

    for (int t = 0; t < seqLen; t++) {
      final offset = t * vocabSize;
      var maxIdx = 0;
      var maxVal = double.negativeInfinity;

      for (int v = 0; v < vocabSize; v++) {
        final val = floats[offset + v];
        if (val > maxVal) {
          maxVal = val;
          maxIdx = v;
        }
      }

      // Index 0 = EOS -> stop
      if (maxIdx == 0) break;

      // Map to charset: charList[maxIdx - 1]
      final charIdx = maxIdx - 1;
      if (charIdx >= 0 && charIdx < _charList.length) {
        result.write(_charList[charIdx]);
      }
    }

    return result.toString();
  }

  /// Fallback greedy decode when shape is unknown.
  String _greedyDecode(List<double> floats, int vocabSize) {
    final seqLen = floats.length ~/ vocabSize;
    return _greedyDecodeWithShape(floats, seqLen, vocabSize);
  }

  /// Close the session and release resources.
  Future<void> dispose() async {
    await _session?.close();
    _session = null;
  }
}

/// Extension to iterate over Unicode characters (grapheme clusters).
extension on String {
  Iterable<String> get characters sync* {
    final runes = this.runes.toList();
    for (final rune in runes) {
      yield String.fromCharCode(rune);
    }
  }
}
