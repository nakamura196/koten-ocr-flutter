import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:path_provider/path_provider.dart';
import '../l10n/app_localizations.dart';
import '../ocr/native_image_processor.dart';
import '../providers/app_providers.dart';

/// Image cropping view using crop_your_image (pure Flutter).
/// No native Activity, so no Android back gesture conflicts.
class CropView extends ConsumerStatefulWidget {
  const CropView({super.key});

  @override
  ConsumerState<CropView> createState() => _CropViewState();
}

class _CropViewState extends ConsumerState<CropView> {
  final _cropController = CropController();
  Uint8List? _imageBytes;
  Rect? _initialArea;
  bool _isCropping = false;
  int _rotation = 0; // 0, 90, 180, 270

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    final preCropImage = ref.read(preCropImageProvider);
    if (preCropImage == null) {
      _cancelCrop();
      return;
    }

    // Resize for display using native BitmapFactory (fast, memory-efficient)
    Uint8List bytes;
    try {
      final tempDir = await getTemporaryDirectory();
      final resizedPath = '${tempDir.path}/crop_display.jpg';
      await NativeImageProcessor.resizeForDisplay(
          preCropImage.path, resizedPath);
      bytes = await File(resizedPath).readAsBytes();
    } catch (e) {
      debugPrint('Native resize failed, using original: $e');
      bytes = await preCropImage.readAsBytes();
    }

    // Decode image size to set initial crop area to full image
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final area = Rect.fromLTWH(
        0, 0, frame.image.width.toDouble(), frame.image.height.toDouble());
    frame.image.dispose();
    codec.dispose();

    if (mounted) {
      setState(() {
        _imageBytes = bytes;
        _initialArea = area;
      });
    }
  }

  void _cancelCrop() {
    ref.read(preCropImageProvider.notifier).state = null;
    ref.read(croppedPreviewProvider.notifier).state = null;
    ref.read(appStateProvider.notifier).state = AppState.camera;
  }

  void _skipCrop() {
    final preCropImage = ref.read(preCropImageProvider);
    if (preCropImage != null) {
      ref.read(croppedPreviewProvider.notifier).state = preCropImage;
      ref.read(appStateProvider.notifier).state = AppState.confirmCrop;
    } else {
      _cancelCrop();
    }
  }

  void _doCrop() {
    if (_isCropping) return;
    setState(() => _isCropping = true);
    _cropController.crop();
  }

  void _rotate() {
    setState(() {
      _rotation = (_rotation + 90) % 360;
    });
  }

  Future<void> _onCropped(Uint8List croppedBytes) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final file = File(
          '${tempDir.path}/cropped_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await file.writeAsBytes(croppedBytes);

      if (!mounted) return;

      ref.read(croppedPreviewProvider.notifier).state = file;
      ref.read(appStateProvider.notifier).state = AppState.confirmCrop;
    } catch (e) {
      debugPrint('Crop save error: $e');
      if (mounted) setState(() => _isCropping = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    // Disable system edge gestures on this screen
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancelCrop();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: _cancelCrop,
          ),
          title: Text(l10n.crop),
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.rotate_right),
              onPressed: _rotate,
              tooltip: 'Rotate',
            ),
            TextButton(
              onPressed: _skipCrop,
              child: Text(
                l10n.skipCrop,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          ],
        ),
        body: _imageBytes == null
            ? const Center(
                child: CircularProgressIndicator(color: Colors.white),
              )
            : Column(
                children: [
                  Expanded(
                    child: Crop(
                      controller: _cropController,
                      image: _imageBytes!,
                      onCropped: _onCropped,
                      initialArea: _initialArea,
                      cornerDotBuilder: (size, edgeAlignment) {
                        return const DotControl(
                          color: Colors.white,
                        );
                      },
                      maskColor: Colors.black.withValues(alpha: 0.6),
                      baseColor: Colors.black,
                      progressIndicator: const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                      interactive: false,
                    ),
                  ),
                  // Bottom action button
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _isCropping ? null : _doCrop,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: _isCropping
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  l10n.crop,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  @override
  void dispose() {
    // Restore system UI
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }
}
