import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import '../ocr/ocr_engine.dart';
import '../models/detection.dart';
import '../models/ocr_result.dart';
import '../services/history_manager.dart';
import '../services/translation_service.dart';
import '../services/review_service.dart';
import '../services/update_service.dart';

// ---------------------------------------------------------------------------
// Enums
// ---------------------------------------------------------------------------

enum AppState { camera, cropping, confirmCrop, processing, result }

enum AppTheme { system, light, dark }

// ---------------------------------------------------------------------------
// OCR Engine Notifier
// ---------------------------------------------------------------------------

/// All model files that may need to be copied from assets.
const _allModelFiles = [
  // Koten models
  'rtmdet-s-1280x1280.onnx',
  'parseq-ndl-32x384-tiny-10.onnx',
  'NDLmoji.yaml',
  'ndl.yaml',
  // NDL models
  'deim-s-1024x1024.onnx',
  'parseq-ndl-16x256-30-tiny-192epoch-tegaki3.onnx',
  'parseq-ndl-16x384-50-tiny-146epoch-tegaki2.onnx',
  'parseq-ndl-16x768-100-tiny-165epoch-tegaki2.onnx',
  'ndl-deim.yaml',
];

class OCREngineNotifier extends ChangeNotifier {
  final OCREngine _engine = OCREngine();

  OCREngineState get state => _engine.state;
  double get progress => _engine.progress;
  String? get errorMessage => _engine.errorMessage;
  OCRMode get currentMode => _engine.currentMode;
  bool get isLoadingModels => _engine.isLoadingModels;

  String? _modelsPath;

  /// Initialize the OCR engine by copying models from assets to temp dir
  /// and loading them.
  Future<void> initialize([String? modelDir]) async {
    try {
      _engine.state = OCREngineState.loading;
      _engine.progress = 0;
      notifyListeners();

      if (modelDir != null) {
        _modelsPath = modelDir;
        await _engine.initialize(modelDir);
      } else {
        // Copy asset files to a temp directory so ONNX Runtime can read them
        final tempDir = await getTemporaryDirectory();
        final modelsDir = Directory('${tempDir.path}/ocr_models');
        if (!await modelsDir.exists()) {
          await modelsDir.create(recursive: true);
        }
        _modelsPath = modelsDir.path;

        // Copy model files from assets
        for (final fileName in _allModelFiles) {
          final file = File('${modelsDir.path}/$fileName');
          if (!await file.exists()) {
            try {
              final data = await rootBundle.load('assets/models/$fileName');
              await file.writeAsBytes(data.buffer.asUint8List());
            } catch (e) {
              // Model file not in assets yet - will fail at engine.initialize
              debugPrint('Could not copy asset $fileName: $e');
            }
          }
        }

        await _engine.initialize(modelsDir.path);
      }
      notifyListeners();
    } catch (e) {
      _engine.state = OCREngineState.error;
      _engine.errorMessage = e.toString();
      notifyListeners();
    }
  }

  /// Switch OCR mode (lazy loads models if needed).
  Future<void> switchMode(OCRMode mode) async {
    if (mode == _engine.currentMode) return;
    notifyListeners();
    try {
      await _engine.switchMode(mode);
    } catch (e) {
      _engine.errorMessage = 'Failed to load models: $e';
    }
    notifyListeners();
  }

  Future<OCRResult> process(img.Image image, {String? imageFilePath}) async {
    return _engine.process(image, imageFilePath: imageFilePath);
  }

  @override
  void dispose() {
    _engine.dispose();
    super.dispose();
  }
}

// ---------------------------------------------------------------------------
// Providers
// ---------------------------------------------------------------------------

// OCR Engine provider
final ocrEngineProvider =
    ChangeNotifierProvider<OCREngineNotifier>((ref) => OCREngineNotifier());

// App state provider
final appStateProvider = StateProvider<AppState>((ref) => AppState.camera);

// Current image providers (File for display, img.Image for OCR processing)
final capturedImageProvider = StateProvider<img.Image?>((ref) => null);
final preCropImageProvider = StateProvider<File?>((ref) => null);
final croppedPreviewProvider = StateProvider<File?>((ref) => null);
final capturedImageFileProvider = StateProvider<File?>((ref) => null);

// OCR result provider
final ocrResultProvider = StateProvider<OCRResult?>((ref) => null);

// Editable detections (user can modify text in result view)
final editableDetectionsProvider =
    StateProvider<List<Detection>>((ref) => []);

// Currently selected detection index in result view
final selectedDetectionIndexProvider = StateProvider<int?>((ref) => null);

// Error message from OCR processing
final errorMessageProvider = StateProvider<String?>((ref) => null);

// Translation providers
final translatedTextProvider = StateProvider<String?>((ref) => null);

// History providers
final cameFromHistoryProvider = StateProvider<bool>((ref) => false);
final currentHistoryItemIdProvider = StateProvider<String?>((ref) => null);
final historyItemsProvider =
    StateProvider<List<HistoryItem>>((ref) => []);

// Processing task
final processingTaskProvider =
    StateNotifierProvider<ProcessingTaskNotifier, bool>(
  (ref) => ProcessingTaskNotifier(),
);

class ProcessingTaskNotifier extends StateNotifier<bool> {
  ProcessingTaskNotifier() : super(false);
  void start() => state = true;
  void cancel() => state = false;
}

// Translation service provider (singleton)
final translationServiceProvider = Provider<TranslationService>((ref) {
  return TranslationService.shared;
});

// History manager provider (singleton)
final historyManagerProvider = Provider<HistoryManager>((ref) {
  return HistoryManager.shared;
});

// OCR mode provider
final ocrModeProvider = StateProvider<OCRMode>((ref) => OCRMode.koten);

// Settings providers
final appThemeProvider = StateProvider<AppTheme>((ref) => AppTheme.system);
final appLanguageProvider = StateProvider<String>((ref) => 'system');
final hasCompletedOnboardingProvider = StateProvider<bool>((ref) => false);
final saveToLibraryProvider = StateProvider<bool>((ref) => false);

// Review & update service providers (singletons)
final reviewServiceProvider = Provider<ReviewService>((ref) {
  return ReviewService.shared;
});
final updateServiceProvider = Provider<UpdateService>((ref) {
  return UpdateService.shared;
});
