import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import '../models/detection.dart';

/// DEIM-S object detector for modern Japanese text detection (NDLOCR-Lite).
///
/// Port of the iOS DEIMDetector. Uses an 800x800 input ONNX model with
/// ImageNet normalization and NMS post-processing.
class DEIMDetector {
  OrtSession? _session;
  final int inputWidth = 800;
  final int inputHeight = 800;
  final double scoreThreshold;
  final double iouThreshold;
  final int maxDetections;
  Map<int, String> _classNames = {};

  DEIMDetector({
    this.scoreThreshold = 0.2,
    this.iouThreshold = 0.2,
    this.maxDetections = 100,
  });

  /// Load the ONNX model from a file path and class names from config.
  Future<void> loadModel(String modelPath, String configPath) async {
    final ort = OnnxRuntime();
    _session = await ort.createSession(modelPath);
    _classNames = _loadClassNames(configPath);
  }

  /// Load the ONNX model from a Flutter asset.
  Future<void> loadModelFromAsset(String assetPath, String configPath) async {
    final ort = OnnxRuntime();
    _session = await ort.createSessionFromAsset(assetPath);
    _classNames = _loadClassNames(configPath);
  }

  /// Parse class names from ndl-deim.yaml.
  static Map<int, String> _loadClassNames(String path) {
    final content = File(path).readAsStringSync();
    final names = <int, String>{};
    var inNames = false;
    for (final line in content.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.startsWith('names:')) {
        inNames = true;
        continue;
      }
      if (inNames) {
        final parts = trimmed.split(':');
        if (parts.length >= 2) {
          final idx = int.tryParse(parts[0].trim());
          if (idx != null) {
            names[idx] = parts.sublist(1).join(':').trim();
          }
        } else if (trimmed.isNotEmpty && !trimmed.startsWith('#')) {
          break;
        }
      }
    }
    return names;
  }

  /// Detect text regions in the given RGBA pixel buffer.
  Future<List<Detection>> detect(
      Uint8List rgbaPixels, int imageWidth, int imageHeight) async {
    if (_session == null) {
      throw StateError('Model not loaded. Call loadModel() first.');
    }

    final tensorData = preprocess(rgbaPixels, imageWidth, imageHeight);
    final maxWH = max(imageWidth, imageHeight);

    // Create image input tensor [1, 3, 800, 800]
    final inputTensor = await OrtValue.fromList(
      tensorData.toList(),
      [1, 3, inputHeight, inputWidth],
    );

    // Create orig_target_sizes input [1, 2] as Int64
    // Must use Int64List explicitly - plain List<int> becomes Int32
    final sizeTensor = await OrtValue.fromList(
      Int64List.fromList([inputHeight, inputWidth]),
      [1, 2],
    );

    try {
      final inputNames = _session!.inputNames;
      if (inputNames.length < 2) {
        throw StateError(
            'DEIMDetector: expected at least 2 input names, got ${inputNames.length}');
      }

      final results = await _session!.run({
        inputNames[0]: inputTensor,
        inputNames[1]: sizeTensor,
      });

      return await _postprocess(results, imageWidth, imageHeight, maxWH);
    } finally {
      inputTensor.dispose();
      sizeTensor.dispose();
    }
  }

  /// Preprocess RGBA pixels into a normalized NCHW Float32 tensor.
  ///
  /// Optimized: resize first to scaled dimensions, then pad to 800x800.
  /// ImageNet normalization: means=[0.485, 0.456, 0.406], stds=[0.229, 0.224, 0.225]
  Float32List preprocess(Uint8List rgbaPixels, int origW, int origH) {
    final maxWH = max(origW, origH);
    if (maxWH == 0) return Float32List(3 * inputWidth * inputHeight);

    final ratio = inputWidth / maxWH;
    final scaledW = max(1, (origW * ratio).round());
    final scaledH = max(1, (origH * ratio).round());

    // Resize to scaled dimensions first (memory optimization)
    final resized = _resizeRGBA(rgbaPixels, origW, origH, scaledW, scaledH);

    final pixelCount = inputWidth * inputHeight;
    final tensor = Float32List(3 * pixelCount);

    const means = [0.485, 0.456, 0.406]; // RGB
    const stds = [0.229, 0.224, 0.225]; // RGB

    // Fill with normalized black padding
    for (int c = 0; c < 3; c++) {
      final padValue = -means[c] / stds[c];
      final offset = c * pixelCount;
      for (int i = 0; i < pixelCount; i++) {
        tensor[offset + i] = padValue;
      }
    }

    // Write resized image pixels (top-left corner)
    for (int y = 0; y < scaledH; y++) {
      for (int x = 0; x < scaledW; x++) {
        final pixelIdx = (y * scaledW + x) * 4;
        final tensorBase = y * inputWidth + x;
        for (int c = 0; c < 3; c++) {
          final value = resized[pixelIdx + c] / 255.0;
          tensor[c * pixelCount + tensorBase] = (value - means[c]) / stds[c];
        }
      }
    }

    return tensor;
  }

  /// Bilinear resize of RGBA pixel buffer.
  Uint8List _resizeRGBA(
      Uint8List src, int srcW, int srcH, int dstW, int dstH) {
    final dst = Uint8List(dstW * dstH * 4);
    final xRatio = srcW > 1 ? (srcW - 1) / max(1, dstW - 1) : 0.0;
    final yRatio = srcH > 1 ? (srcH - 1) / max(1, dstH - 1) : 0.0;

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

  /// Postprocess model outputs into Detection objects.
  ///
  /// DEIM outputs: labels [N], bboxes [N*4], scores [N], char_counts [N] (optional)
  Future<List<Detection>> _postprocess(
      Map<String, OrtValue> outputs, int origW, int origH, int maxWH) async {
    final outputNames = _session!.outputNames;
    if (outputNames.length < 3) return [];

    final labelsValue = outputs[outputNames[0]];
    final bboxesValue = outputs[outputNames[1]];
    final scoresValue = outputs[outputNames[2]];
    if (labelsValue == null || bboxesValue == null || scoresValue == null) {
      return [];
    }

    try {
      final labelsList = await labelsValue.asFlattenedList();
      final bboxesList = await bboxesValue.asFlattenedList();
      final scoresList = await scoresValue.asFlattenedList();

      final labels = labelsList.map((e) => (e as num).toInt()).toList();
      final bboxes = bboxesList.map((e) => (e as num).toDouble()).toList();
      final scores = scoresList.map((e) => (e as num).toDouble()).toList();

      // Optional char_counts output
      List<double>? charCounts;
      if (outputNames.length >= 4) {
        final charCountValue = outputs[outputNames[3]];
        if (charCountValue != null) {
          final charCountList = await charCountValue.asFlattenedList();
          charCounts =
              charCountList.map((e) => (e as num).toDouble()).toList();
          charCountValue.dispose();
        }
      }

      final numDetections = scores.length;
      final detections = <Detection>[];

      // Scale factors: model outputs in input coords, map back to original
      final scaleX = maxWH / inputWidth;
      final scaleY = maxWH / inputHeight;

      for (int i = 0; i < numDetections; i++) {
        final score = scores[i];
        if (score < scoreThreshold) continue;

        final label = labels[i];
        // Python code: class_index = int(label) - 1
        final classIndex = label - 1;
        if (classIndex < 0) continue;

        final className = _classNames[classIndex] ?? 'class_$classIndex';

        // Only keep line_* classes (skip text_block and block_* classes)
        if (!className.startsWith('line_')) continue;

        final x1 = bboxes[i * 4 + 0] * scaleX;
        final y1 = bboxes[i * 4 + 1] * scaleY;
        final x2 = bboxes[i * 4 + 2] * scaleX;
        final y2 = bboxes[i * 4 + 3] * scaleY;

        final box = <int>[
          max(0, x1.round()),
          max(0, y1.round()),
          min(origW, x2.round()),
          min(origH, y2.round()),
        ];

        final predCharCount = charCounts != null && i < charCounts.length
            ? charCounts[i]
            : 100.0;

        detections.add(Detection(
          box: box,
          score: score,
          classId: classIndex,
          className: className,
          predCharCount: predCharCount,
        ));
      }

      // Sort by score descending
      detections.sort((a, b) => b.score.compareTo(a.score));

      // Apply NMS
      final nmsResult = _applyNMS(detections, iouThreshold);

      return nmsResult.length > maxDetections
          ? nmsResult.sublist(0, maxDetections)
          : nmsResult;
    } finally {
      labelsValue.dispose();
      bboxesValue.dispose();
      scoresValue.dispose();
    }
  }

  /// Apply Non-Maximum Suppression to remove overlapping detections.
  List<Detection> _applyNMS(List<Detection> detections, double iouThreshold) {
    final kept = <Detection>[];

    for (final det in detections) {
      var shouldKeep = true;
      for (final existing in kept) {
        if (_computeIoU(det.box, existing.box) > iouThreshold) {
          shouldKeep = false;
          break;
        }
      }
      if (shouldKeep) {
        kept.add(det);
      }
    }

    return kept;
  }

  /// Compute Intersection over Union between two boxes [x1, y1, x2, y2].
  double _computeIoU(List<int> a, List<int> b) {
    if (a.length < 4 || b.length < 4) return 0;
    final x1 = max(a[0], b[0]);
    final y1 = max(a[1], b[1]);
    final x2 = min(a[2], b[2]);
    final y2 = min(a[3], b[3]);

    final interW = max(0, x2 - x1);
    final interH = max(0, y2 - y1);
    final interArea = interW * interH;

    final areaA = (a[2] - a[0]) * (a[3] - a[1]);
    final areaB = (b[2] - b[0]) * (b[3] - b[1]);
    final unionArea = areaA + areaB - interArea;

    if (unionArea <= 0) return 0;
    return interArea / unionArea;
  }

  /// Detect using a pre-built Float32 NCHW tensor (from native preprocessing).
  Future<List<Detection>> detectWithTensor(
      Float32List tensorData, int origW, int origH) async {
    if (_session == null) {
      throw StateError('Model not loaded. Call loadModel() first.');
    }

    final maxWH = max(origW, origH);

    final inputTensor = await OrtValue.fromList(
      tensorData.toList(),
      [1, 3, inputHeight, inputWidth],
    );

    final sizeTensor = await OrtValue.fromList(
      Int64List.fromList([inputHeight, inputWidth]),
      [1, 2],
    );

    try {
      final inputNames = _session!.inputNames;
      if (inputNames.length < 2) {
        throw StateError(
            'DEIMDetector: expected at least 2 input names, got ${inputNames.length}');
      }

      final results = await _session!.run({
        inputNames[0]: inputTensor,
        inputNames[1]: sizeTensor,
      });

      return await _postprocess(results, origW, origH, maxWH);
    } finally {
      inputTensor.dispose();
      sizeTensor.dispose();
    }
  }

  /// Close the session and release resources.
  Future<void> dispose() async {
    await _session?.close();
    _session = null;
  }
}
