import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../models/detection.dart';
import '../models/ocr_result.dart';
import 'cascade_parseq_recognizer.dart';
import 'deim_detector.dart';
import 'native_batch_recognizer.dart';
import 'native_image_processor.dart';
import 'parseq_recognizer.dart';
import 'reading_order.dart';
import 'rtm_detector.dart';

/// State of the OCR engine.
enum OCREngineState { uninitialized, loading, ready, error }

/// OCR mode selection.
enum OCRMode {
  koten, // 古典籍 (classical Japanese / kuzushiji)
  ndl, // 近代 (modern Japanese / printed text)
}

/// OCR pipeline orchestrator.
///
/// Coordinates detection, recognition, and reading order sorting.
/// Supports dual OCR modes with lazy model loading.
class OCREngine {
  OCREngineState state = OCREngineState.uninitialized;
  double progress = 0;
  String? errorMessage;
  bool isLoadingModels = false;

  // Koten mode models
  RTMDetector? _kotenDetector;
  PARSeqRecognizer? _kotenRecognizer;

  // NDL mode models
  DEIMDetector? _ndlDetector;
  CascadePARSeqRecognizer? _ndlRecognizer;

  // Native parallel recognizer (Android only)
  bool _nativeRecognizerLoaded = false;

  // Shared
  ReadingOrderProcessor? _readingOrder;

  String? _modelDir;
  OCRMode _currentMode = OCRMode.koten;

  OCRMode get currentMode => _currentMode;
  bool get isKotenLoaded => _kotenDetector != null && _kotenRecognizer != null;
  bool get isNdlLoaded => _ndlDetector != null && _ndlRecognizer != null;

  /// Initialize the OCR engine by loading models for the given mode.
  /// Other mode's models are loaded on-demand (lazy loading).
  Future<void> initialize(String modelDir, {OCRMode mode = OCRMode.koten}) async {
    state = OCREngineState.loading;
    progress = 0;
    errorMessage = null;
    _modelDir = modelDir;
    _currentMode = mode;

    try {
      if (mode == OCRMode.koten) {
        await _loadKotenModels(modelDir);
      } else {
        await _loadNdlModels(modelDir);
      }

      _readingOrder = ReadingOrderProcessor();
      progress = 1.0;
      state = OCREngineState.ready;
    } catch (e) {
      state = OCREngineState.error;
      errorMessage = e.toString();
      rethrow;
    }
  }

  /// Initialize from Flutter asset paths (koten mode).
  Future<void> initializeFromAssets(
    String detModelAsset,
    String recModelAsset,
    String charsetFilePath,
  ) async {
    state = OCREngineState.loading;
    progress = 0;
    errorMessage = null;

    try {
      _kotenDetector = RTMDetector();
      await _kotenDetector!.loadModelFromAsset(detModelAsset);
      progress = 0.5;

      _kotenRecognizer = PARSeqRecognizer();
      await _kotenRecognizer!.loadModelFromAsset(recModelAsset, charsetFilePath);
      progress = 0.9;

      _readingOrder = ReadingOrderProcessor();
      progress = 1.0;
      state = OCREngineState.ready;
    } catch (e) {
      state = OCREngineState.error;
      errorMessage = e.toString();
      rethrow;
    }
  }

  /// Switch OCR mode. Loads models on demand if not already loaded.
  Future<void> switchMode(OCRMode mode) async {
    if (_currentMode == mode) return;
    _currentMode = mode;

    if (mode == OCRMode.koten && !isKotenLoaded && _modelDir != null) {
      isLoadingModels = true;
      await _loadKotenModels(_modelDir!);
      isLoadingModels = false;
    } else if (mode == OCRMode.ndl && !isNdlLoaded && _modelDir != null) {
      isLoadingModels = true;
      await _loadNdlModels(_modelDir!);
      isLoadingModels = false;
    }
  }

  Future<void> _loadKotenModels(String modelDir) async {
    _kotenDetector = RTMDetector();
    await _kotenDetector!.loadModel('$modelDir/rtmdet-s-1280x1280.onnx');
    progress = 0.5;

    _kotenRecognizer = PARSeqRecognizer();
    await _kotenRecognizer!.loadModel(
      '$modelDir/parseq-ndl-32x384-tiny-10.onnx',
      '$modelDir/NDLmoji.yaml',
    );
    progress = 0.7;

    // Load native parallel recognizer (Android)
    try {
      await NativeBatchRecognizer.loadModel(
        modelPath: '$modelDir/parseq-ndl-32x384-tiny-10.onnx',
        charsetPath: '$modelDir/NDLmoji.yaml',
        width: 384,
        height: 32,
      );
      _nativeRecognizerLoaded = true;
      debugPrint('Native batch recognizer loaded');
    } catch (e) {
      _nativeRecognizerLoaded = false;
      debugPrint('Native batch recognizer unavailable: $e');
    }
    progress = 0.9;
  }

  Future<void> _loadNdlModels(String modelDir) async {
    _ndlDetector = DEIMDetector();
    await _ndlDetector!.loadModel(
      '$modelDir/deim-s-1024x1024.onnx',
      '$modelDir/ndl-deim.yaml',
    );
    progress = 0.3;

    final charsetPath = '$modelDir/NDLmoji.yaml';

    final rec30 = PARSeqRecognizer(inputWidth: 256, inputHeight: 16);
    await rec30.loadModel(
      '$modelDir/parseq-ndl-16x256-30-tiny-192epoch-tegaki3.onnx',
      charsetPath,
    );
    progress = 0.5;

    final rec50 = PARSeqRecognizer(inputWidth: 384, inputHeight: 16);
    await rec50.loadModel(
      '$modelDir/parseq-ndl-16x384-50-tiny-146epoch-tegaki2.onnx',
      charsetPath,
    );
    progress = 0.7;

    final rec100 = PARSeqRecognizer(inputWidth: 768, inputHeight: 16);
    await rec100.loadModel(
      '$modelDir/parseq-ndl-16x768-100-tiny-165epoch-tegaki2.onnx',
      charsetPath,
    );
    progress = 0.9;

    _ndlRecognizer = CascadePARSeqRecognizer(
      recognizer30: rec30,
      recognizer50: rec50,
      recognizer100: rec100,
    );
  }

  /// Release unused mode's models to free memory.
  void releaseUnusedModels() {
    if (_currentMode == OCRMode.koten) {
      _ndlDetector?.dispose();
      _ndlRecognizer?.dispose();
      _ndlDetector = null;
      _ndlRecognizer = null;
    } else {
      _kotenDetector?.dispose();
      _kotenRecognizer?.dispose();
      _kotenDetector = null;
      _kotenRecognizer = null;
    }
  }

  /// Process an image through the full OCR pipeline.
  /// Pass [imageFilePath] for native-accelerated processing (recommended).
  Future<OCRResult> process(img.Image image,
      {Uint8List? rawImageBytes, String? imageFilePath}) async {
    if (state != OCREngineState.ready) {
      throw StateError(
          'OCR engine not ready. Current state: $state. Call initialize() first.');
    }

    // Try native pipeline first (decode + preprocess in one call)
    if (imageFilePath != null) {
      try {
        if (_currentMode == OCRMode.koten) {
          return await _processKotenNative(imageFilePath, image);
        } else {
          return await _processNdlNative(imageFilePath, image);
        }
      } catch (e) {
        debugPrint('Native pipeline failed, falling back to Dart: $e');
      }
    }

    // Fallback: Dart pipeline
    final rgbaBytes = _imageToRGBA(image);
    if (_currentMode == OCRMode.koten) {
      return _processKoten(image, rgbaBytes, image.width, image.height);
    } else {
      return _processNdl(image, rgbaBytes, image.width, image.height);
    }
  }

  /// Fully native-accelerated koten pipeline.
  /// All heavy processing (decode, preprocess, recognition) happens on native side.
  Future<OCRResult> _processKotenNative(
      String filePath, img.Image image) async {
    // Step 0+1: Native decode + preprocess (returns tensor only, not RGBA)
    final nativeResult =
        await NativeImageProcessor.decodeAndPreprocessRTMDet(filePath);

    // Step 1: Detection with pre-built tensor
    var detections = await _kotenDetector!.detectWithTensor(
        nativeResult.tensor, nativeResult.width, nativeResult.height);

    // Step 2: Native parallel recognition (reads file again on native side)
    if (_nativeRecognizerLoaded) {
      final boxes = detections.map((d) => d.box).toList();
      final texts = await NativeBatchRecognizer.recognizeRegionsFromFile(
        filePath: filePath,
        boxes: boxes,
        concurrency: 4,
      );
      for (int i = 0; i < detections.length && i < texts.length; i++) {
        detections[i].text = texts[i];
      }
    } else {
      await _batchRecognize(detections, image, (det, croppedRGBA, w, h) async {
        return _kotenRecognizer!.recognize(croppedRGBA, w, h);
      });
    }

    return _finalizeWithDims(
        detections, nativeResult.width, nativeResult.height);
  }

  /// Native-accelerated NDL pipeline (detection only; recognition still Dart).
  Future<OCRResult> _processNdlNative(String filePath, img.Image image) async {
    final nativeResult =
        await NativeImageProcessor.decodeAndPreprocessDEIM(filePath);

    var detections = await _ndlDetector!.detectWithTensor(
        nativeResult.tensor, nativeResult.width, nativeResult.height);

    // NDL cascade recognizer — Dart fallback
    final rgbaBytes = _imageToRGBA(image);
    await _batchRecognize(detections, image, (det, croppedRGBA, w, h) async {
      return _ndlRecognizer!.recognize(croppedRGBA, w, h, det.predCharCount);
    });

    return _finalizeWithDims(
        detections, nativeResult.width, nativeResult.height);
  }

  Future<OCRResult> _processKoten(
      img.Image image, Uint8List rgbaBytes, int width, int height) async {
    if (_kotenDetector == null || _kotenRecognizer == null) {
      throw StateError('Koten models not loaded.');
    }

    // Step 1: Detection (Dart preprocessing fallback)
    var detections = await _kotenDetector!.detect(rgbaBytes, width, height);

    // Step 2: Recognition
    if (_nativeRecognizerLoaded) {
      await _nativeBatchRecognize(detections, image, rgbaBytes);
    } else {
      await _batchRecognize(detections, image, (det, croppedRGBA, w, h) async {
        return _kotenRecognizer!.recognize(croppedRGBA, w, h);
      });
    }

    // Step 3: Reading order
    return _finalizeWithDims(detections, width, height);
  }

  /// Native parallel recognition using Kotlin coroutines.
  /// Sends full image + bounding boxes to native side which handles
  /// crop → preprocess → inference all in parallel.
  Future<void> _nativeBatchRecognize(
      List<Detection> detections, img.Image image, Uint8List rgbaBytes) async {
    final boxes = detections.map((d) => d.box).toList();

    final texts = await NativeBatchRecognizer.recognizeRegions(
      rgbaPixels: rgbaBytes,
      imageWidth: image.width,
      imageHeight: image.height,
      boxes: boxes,
      concurrency: 4,
    );

    for (int i = 0; i < detections.length && i < texts.length; i++) {
      detections[i].text = texts[i];
    }
  }

  Future<OCRResult> _processNdl(
      img.Image image, Uint8List rgbaBytes, int width, int height) async {
    if (_ndlDetector == null || _ndlRecognizer == null) {
      throw StateError('NDL models not loaded.');
    }

    // Step 1: Detection (Dart preprocessing fallback)
    var detections = await _ndlDetector!.detect(rgbaBytes, width, height);

    // Step 2: Batched recognition with cascade routing
    await _batchRecognize(detections, image, (det, croppedRGBA, w, h) async {
      return _ndlRecognizer!
          .recognize(croppedRGBA, w, h, det.predCharCount);
    });

    // Step 3: Reading order
    return _finalizeWithDims(detections, width, height);
  }

  /// Batch size for parallel recognition. Default 4.
  int batchSize = 4;

  /// Batched parallel recognition.
  Future<void> _batchRecognize(
    List<Detection> detections,
    img.Image image,
    Future<String> Function(Detection det, Uint8List croppedRGBA, int w, int h)
        recognizeFn,
  ) async {
    final batchSize = this.batchSize;
    for (int start = 0; start < detections.length; start += batchSize) {
      final end =
          (start + batchSize).clamp(0, detections.length);
      final batch = <Future<void>>[];

      for (int i = start; i < end; i++) {
        batch.add(() async {
          final det = detections[i];
          final box = det.box;
          final x = box[0].clamp(0, image.width - 1);
          final y = box[1].clamp(0, image.height - 1);
          final w = (box[2] - box[0]).clamp(1, image.width - x);
          final h = (box[3] - box[1]).clamp(1, image.height - y);

          final cropped =
              img.copyCrop(image, x: x, y: y, width: w, height: h);
          final croppedRGBA = _imageToRGBA(cropped);
          det.text = await recognizeFn(det, croppedRGBA, w, h);
        }());
      }

      await Future.wait(batch);
    }
  }

  OCRResult _finalizeWithDims(List<Detection> detections, int width, int height) {
    detections = _readingOrder!.process(detections, width, height);
    for (int i = 0; i < detections.length; i++) {
      detections[i].id = i;
    }
    final text = detections.map((d) => d.text).join('\n');
    return OCRResult(detections: detections, text: text);
  }

  OCRResult _finalize(List<Detection> detections, img.Image image) {
    detections =
        _readingOrder!.process(detections, image.width, image.height);
    for (int i = 0; i < detections.length; i++) {
      detections[i].id = i;
    }
    final text = detections.map((d) => d.text).join('\n');
    return OCRResult(detections: detections, text: text);
  }

  /// Convert an `image` package Image to RGBA Uint8List.
  /// Uses direct buffer access instead of per-pixel getPixel() for ~10-30x speedup.
  Uint8List _imageToRGBA(img.Image image) {
    return image.getBytes(order: img.ChannelOrder.rgba);
  }

  /// Release all resources.
  Future<void> dispose() async {
    await _kotenDetector?.dispose();
    await _kotenRecognizer?.dispose();
    await _ndlDetector?.dispose();
    await _ndlRecognizer?.dispose();
    _readingOrder = null;
    state = OCREngineState.uninitialized;
    progress = 0;
  }
}
