import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../l10n/app_localizations.dart';
import '../ocr/ocr_engine.dart';
import '../providers/app_providers.dart';

/// Preview image before running OCR, with option to crop and select OCR mode.
class ConfirmCropView extends ConsumerStatefulWidget {
  const ConfirmCropView({super.key});

  @override
  ConsumerState<ConfirmCropView> createState() => _ConfirmCropViewState();
}

class _ConfirmCropViewState extends ConsumerState<ConfirmCropView> {
  void _reCrop() {
    // Go back to crop view (keep preCropImage)
    ref.read(appStateProvider.notifier).state = AppState.cropping;
  }

  void _cancel() {
    ref.read(croppedPreviewProvider.notifier).state = null;
    ref.read(preCropImageProvider.notifier).state = null;
    ref.read(appStateProvider.notifier).state = AppState.camera;
  }

  Future<void> _runOCR(OCRMode mode) async {
    final croppedImage = ref.read(croppedPreviewProvider);
    if (croppedImage == null) return;

    // Switch mode if needed
    final engine = ref.read(ocrEngineProvider);
    if (engine.currentMode != mode) {
      await engine.switchMode(mode);
    }
    ref.read(ocrModeProvider.notifier).state = mode;

    ref.read(capturedImageFileProvider.notifier).state = croppedImage;
    ref.read(croppedPreviewProvider.notifier).state = null;
    ref.read(appStateProvider.notifier).state = AppState.processing;
  }

  @override
  Widget build(BuildContext context) {
    final croppedPreview = ref.watch(croppedPreviewProvider);
    final engine = ref.watch(ocrEngineProvider);
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final isLoading = engine.isLoadingModels;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(l10n.confirm),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _cancel,
        ),
        actions: [
          IconButton(
            onPressed: _reCrop,
            icon: const Icon(Icons.crop),
            tooltip: l10n.reCrop,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Image preview
            Expanded(
              child: Center(
                child: croppedPreview != null
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            croppedPreview,
                            fit: BoxFit.contain,
                          ),
                        ),
                      )
                    : Text(
                        'No image',
                        style: TextStyle(
                          color: theme.colorScheme.secondary,
                        ),
                      ),
              ),
            ),

            // Loading indicator
            if (isLoading)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                    Text(l10n.loadingModelsSwitch),
                  ],
                ),
              ),

            // OCR mode selection buttons
            Padding(
              padding: const EdgeInsets.only(bottom: 40, top: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _OcrModeButton(
                    label: l10n.ocrModeKoten,
                    icon: Icons.auto_stories,
                    color: Colors.orange,
                    onPressed: isLoading ? null : () => _runOCR(OCRMode.koten),
                  ),
                  const SizedBox(width: 16),
                  _OcrModeButton(
                    label: l10n.ocrModeNdl,
                    icon: Icons.article,
                    color: Colors.blue,
                    onPressed: isLoading ? null : () => _runOCR(OCRMode.ndl),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OcrModeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;

  const _OcrModeButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 14,
        ),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}
