import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import '../models/detection.dart';

/// RTMDet-S object detector for text line detection.
///
/// Port of the iOS RTMDetector. Uses a 1024x1024 input ONNX model with
/// letterbox preprocessing and ImageNet-style normalization.
class RTMDetector {
  OrtSession? _session;
  final int inputWidth = 1024;
  final int inputHeight = 1024;
  final double scoreThreshold;
  final int maxDetections;

  RTMDetector({this.scoreThreshold = 0.3, this.maxDetections = 100});

  /// Load the ONNX model from a file path.
  Future<void> loadModel(String modelPath) async {
    final ort = OnnxRuntime();
    _session = await ort.createSession(modelPath);
  }

  /// Load the ONNX model from a Flutter asset path.
  Future<void> loadModelFromAsset(String assetPath) async {
    final ort = OnnxRuntime();
    _session = await ort.createSessionFromAsset(assetPath);
  }

  /// Detect text regions in the given RGBA pixel buffer.
  ///
  /// [rgbaPixels] - Raw RGBA pixel data (4 bytes per pixel).
  /// [imageWidth] - Width of the source image.
  /// [imageHeight] - Height of the source image.
  ///
  /// Returns a list of [Detection] objects sorted by score (descending).
  Future<List<Detection>> detect(
      Uint8List rgbaPixels, int imageWidth, int imageHeight) async {
    if (_session == null) {
      throw StateError('Model not loaded. Call loadModel() first.');
    }

    // Preprocess: letterbox resize + normalize
    final tensorData = preprocess(rgbaPixels, imageWidth, imageHeight);

    // Create input tensor [1, 3, 1024, 1024]
    final inputTensor = await OrtValue.fromList(
      tensorData.toList(),
      [1, 3, inputHeight, inputWidth],
    );

    try {
      // Run inference
      final inputName = _session!.inputNames[0];
      final results = await _session!.run({inputName: inputTensor});

      // Postprocess
      return await _postprocess(results, imageWidth, imageHeight);
    } finally {
      inputTensor.dispose();
    }
  }

  /// Preprocess RGBA pixels into a normalized NCHW Float32 tensor.
  ///
  /// Replicates the iOS preprocessing exactly:
  /// - Letterbox resize to 1024x1024 with black padding
  /// - Channels are R, G, B (from RGBA input)
  /// - Normalization: means=[123.675, 116.28, 103.53] stds=[58.395, 57.12, 57.375]
  ///   (RGB order, matching the iOS code)
  /// - NCHW layout
  Float32List preprocess(Uint8List rgbaPixels, int origW, int origH) {
    final maxWH = max(origW, origH);
    final drawW = (origW * inputWidth / maxWH).round();
    final drawH = (origH * inputHeight / maxWH).round();

    // Bilinear resize the RGBA image to drawW x drawH
    final resized = _resizeRGBA(rgbaPixels, origW, origH, drawW, drawH);

    final pixelCount = inputWidth * inputHeight;
    final tensor = Float32List(3 * pixelCount);

    // RGB normalization (matching iOS code exactly)
    const means = [123.675, 116.28, 103.53]; // R, G, B
    const stds = [58.395, 57.12, 57.375]; // R, G, B

    for (int y = 0; y < inputHeight; y++) {
      for (int x = 0; x < inputWidth; x++) {
        final tensorBase = y * inputWidth + x;
        if (x < drawW && y < drawH) {
          final pixelIdx = (y * drawW + x) * 4;
          for (int c = 0; c < 3; c++) {
            tensor[c * pixelCount + tensorBase] =
                (resized[pixelIdx + c] - means[c]) / stds[c];
          }
        } else {
          // Black padding: (0 - mean) / std
          for (int c = 0; c < 3; c++) {
            tensor[c * pixelCount + tensorBase] = -means[c] / stds[c];
          }
        }
      }
    }
    return tensor;
  }

  /// Bilinear resize of RGBA pixel buffer.
  Uint8List _resizeRGBA(
      Uint8List src, int srcW, int srcH, int dstW, int dstH) {
    final dst = Uint8List(dstW * dstH * 4);

    for (int y = 0; y < dstH; y++) {
      final srcY = y * (srcH - 1) / (dstH - 1).toDouble();
      final y0 = srcY.floor().clamp(0, srcH - 1);
      final y1 = (y0 + 1).clamp(0, srcH - 1);
      final fy = srcY - y0;

      for (int x = 0; x < dstW; x++) {
        final srcX = x * (srcW - 1) / (dstW - 1).toDouble();
        final x0 = srcX.floor().clamp(0, srcW - 1);
        final x1 = (x0 + 1).clamp(0, srcW - 1);
        final fx = srcX - x0;

        final dstIdx = (y * dstW + x) * 4;

        // Bilinear interpolation for each channel (R, G, B, A)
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

  /// Postprocess model outputs into Detection objects.
  ///
  /// Output format:
  /// - "dets": [N*5] floats -> x1, y1, x2, y2, score per detection
  /// - "labels": [N] int64 -> class ID per detection
  Future<List<Detection>> _postprocess(
      Map<String, OrtValue> outputs, int origW, int origH) async {
    final detsValue = outputs['dets'];
    final labelsValue = outputs['labels'];
    if (detsValue == null || labelsValue == null) return [];

    try {
      final detsList = await detsValue.asFlattenedList();
      final labelsList = await labelsValue.asFlattenedList();

      // Convert to typed lists
      final dets = detsList.map((e) => (e as num).toDouble()).toList();
      final labels = labelsList.map((e) => (e as num).toInt()).toList();

      final numDetections = dets.length ~/ 5;
      final maxWH = max(origW, origH);
      final detections = <Detection>[];

      for (int i = 0; i < numDetections; i++) {
        final score = dets[i * 5 + 4];
        if (score < scoreThreshold) continue;

        final x1Norm = dets[i * 5 + 0];
        final y1Norm = dets[i * 5 + 1];
        final x2Norm = dets[i * 5 + 2];
        final y2Norm = dets[i * 5 + 3];
        final classId = labels[i];

        // Scale back to original coordinates
        final x1Orig = x1Norm / inputWidth * maxWH;
        final y1Orig = y1Norm / inputHeight * maxWH;
        final x2Orig = x2Norm / inputWidth * maxWH;
        final y2Orig = y2Norm / inputHeight * maxWH;

        // Expand height by 2%
        final boxHeight = y2Orig - y1Orig;
        final verticalPad = boxHeight * 0.02;
        final y1Adj = y1Orig - verticalPad;
        final y2Adj = y2Orig + verticalPad;

        // Clamp and round
        final box = <int>[
          max(0, x1Orig.round()),
          max(0, y1Adj.round()),
          min(origW, x2Orig.round()),
          min(origH, y2Adj.round()),
        ];

        detections.add(Detection(
          box: box,
          score: score,
          classId: classId,
          className: classId == 0 ? 'text' : 'class_$classId',
        ));
      }

      // Sort by score descending and limit
      detections.sort((a, b) => b.score.compareTo(a.score));
      if (detections.length > maxDetections) {
        return detections.sublist(0, maxDetections);
      }
      return detections;
    } finally {
      detsValue.dispose();
      labelsValue.dispose();
    }
  }

  /// Detect using a pre-built Float32 NCHW tensor (from native preprocessing).
  Future<List<Detection>> detectWithTensor(
      Float32List tensorData, int origW, int origH) async {
    if (_session == null) {
      throw StateError('Model not loaded. Call loadModel() first.');
    }

    final inputTensor = await OrtValue.fromList(
      tensorData.toList(),
      [1, 3, inputHeight, inputWidth],
    );

    try {
      final inputName = _session!.inputNames[0];
      final results = await _session!.run({inputName: inputTensor});
      return await _postprocess(results, origW, origH);
    } finally {
      inputTensor.dispose();
    }
  }

  /// Close the session and release resources.
  Future<void> dispose() async {
    await _session?.close();
    _session = null;
  }
}
