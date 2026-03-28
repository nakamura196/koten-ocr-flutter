import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';

/// Shows progress during OCR processing.
/// Starts OCR automatically on appear and navigates to result when done.
class ProcessingView extends ConsumerStatefulWidget {
  const ProcessingView({super.key});

  @override
  ConsumerState<ProcessingView> createState() => _ProcessingViewState();
}

class _ProcessingViewState extends ConsumerState<ProcessingView> {
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startOCR();
    });
  }

  Future<void> _startOCR() async {
    if (_isProcessing) return;
    _isProcessing = true;

    final capturedImageFile = ref.read(capturedImageFileProvider);
    if (capturedImageFile == null) {
      debugPrint('OCR: No image file to process');
      if (mounted) {
        ref.read(appStateProvider.notifier).state = AppState.camera;
      }
      return;
    }

    try {
      debugPrint('OCR: Reading image file...');
      // Decode image in an isolate to avoid blocking UI
      final bytes = await capturedImageFile.readAsBytes();
      final image = await compute(_decodeImage, bytes);

      if (image == null) {
        throw Exception('Failed to decode image');
      }

      debugPrint('OCR: Image decoded (${image.width}x${image.height}), starting OCR...');

      // Run OCR (pass file path for native-accelerated processing)
      final engine = ref.read(ocrEngineProvider);
      final result = await engine.process(image,
          imageFilePath: capturedImageFile.path);

      debugPrint('OCR: Complete! ${result.detections.length} detections');

      if (!mounted) return;

      // Store results
      ref.read(capturedImageProvider.notifier).state = image;
      ref.read(ocrResultProvider.notifier).state = result;
      ref.read(editableDetectionsProvider.notifier).state =
          List.from(result.detections);
      ref.read(appStateProvider.notifier).state = AppState.result;
    } catch (e) {
      debugPrint('OCR Error: $e');
      if (!mounted) return;
      ref.read(errorMessageProvider.notifier).state = e.toString();
      ref.read(appStateProvider.notifier).state = AppState.camera;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('OCR Error: $e')),
      );
    }
  }

  static img.Image? _decodeImage(Uint8List bytes) {
    return img.decodeImage(bytes);
  }

  void _cancelProcessing(WidgetRef ref) {
    ref.read(processingTaskProvider.notifier).cancel();
    ref.read(appStateProvider.notifier).state = AppState.camera;
  }

  @override
  Widget build(BuildContext context) {
    final capturedImageFile = ref.watch(capturedImageFileProvider);
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (capturedImageFile != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 300),
                      child: Image.file(
                        capturedImageFile,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                const SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.recognizingText,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 24),
                TextButton(
                  onPressed: () => _cancelProcessing(ref),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 10,
                    ),
                    backgroundColor: Colors.red.withValues(alpha: 0.1),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    l10n.cancel,
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
