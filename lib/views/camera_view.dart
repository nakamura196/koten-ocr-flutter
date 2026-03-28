import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import '../providers/app_providers.dart';
import '../l10n/app_localizations.dart';
import '../services/camera_service.dart';
import 'history_view.dart';
import 'settings_view.dart';

/// Camera preview with capture, flash toggle, gallery picker.
/// Ports the iOS CameraView + ContentView camera overlay.
class CameraView extends ConsumerStatefulWidget {
  final CameraService? cameraService;

  const CameraView({super.key, this.cameraService});

  @override
  ConsumerState<CameraView> createState() => _CameraViewState();
}

class _CameraViewState extends ConsumerState<CameraView>
    with WidgetsBindingObserver {
  late final CameraService _cameraService;
  bool _isInitialized = false;
  bool _isFlashOn = false;
  bool _isTakingPicture = false;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _cameraService = widget.cameraService ?? CameraService();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraService.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_cameraService.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      _cameraService.dispose();
      if (mounted) setState(() => _isInitialized = false);
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  Future<void> _initCamera() async {
    try {
      await _cameraService.initialize();
      if (mounted) setState(() => _isInitialized = _cameraService.isInitialized);
    } catch (e) {
      debugPrint('Camera init error: $e');
      if (mounted) setState(() => _isInitialized = false);
    }
  }

  Future<void> _toggleFlash() async {
    if (_cameraService.controller == null) return;
    setState(() => _isFlashOn = !_isFlashOn);
    await _cameraService.setFlashMode(
      _isFlashOn ? FlashMode.torch : FlashMode.off,
    );
  }

  Future<void> _capturePhoto() async {
    if (_cameraService.controller == null || _isTakingPicture) return;
    setState(() => _isTakingPicture = true);

    try {
      final xFile = await _cameraService.takePicture();
      if (xFile == null) return;
      final imageFile = File(xFile.path);

      // Set pre-crop image and navigate to cropping
      ref.read(preCropImageProvider.notifier).state = imageFile;
      ref.read(appStateProvider.notifier).state = AppState.cropping;
    } catch (e) {
      debugPrint('Capture error: $e');
    } finally {
      if (mounted) setState(() => _isTakingPicture = false);
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
      );
      if (pickedFile == null) return;

      final imageFile = File(pickedFile.path);
      ref.read(preCropImageProvider.notifier).state = imageFile;
      ref.read(appStateProvider.notifier).state = AppState.cropping;
    } catch (e) {
      debugPrint('Gallery pick error: $e');
    }
  }

  void _showHistory() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const HistoryView(),
    );
  }

  void _showSettings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const SettingsView(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = _cameraService.controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Camera preview
          if (_isInitialized && controller != null)
            Positioned.fill(
              child: CameraPreview(controller),
            )
          else
            Center(
              child: Text(
                l10n.noCamera,
                style: const TextStyle(color: Colors.grey, fontSize: 16),
              ),
            ),

          // Overlay controls
          SafeArea(
            child: Column(
              children: [
                // Top bar: history, flash, settings
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      // History button
                      _CircleButton(
                        icon: Icons.history,
                        onPressed: _showHistory,
                        tooltip: l10n.history,
                      ),
                      const Spacer(),
                      // Flash toggle
                      if (_isInitialized)
                        _CircleButton(
                          icon: _isFlashOn
                              ? Icons.flash_on
                              : Icons.flash_off,
                          iconColor:
                              _isFlashOn ? Colors.yellow : Colors.white,
                          onPressed: _toggleFlash,
                          tooltip: l10n.flash,
                        ),
                      const SizedBox(width: 12),
                      // Settings button
                      _CircleButton(
                        icon: Icons.settings,
                        onPressed: _showSettings,
                        tooltip: l10n.settings,
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                // Bottom bar: gallery, shutter
                Padding(
                  padding: const EdgeInsets.only(
                    left: 30,
                    right: 30,
                    bottom: 40,
                  ),
                  child: Row(
                    children: [
                      // Gallery button
                      _CircleButton(
                        icon: Icons.photo_library,
                        size: 60,
                        iconSize: 24,
                        onPressed: _pickFromGallery,
                        tooltip: l10n.gallery,
                      ),
                      const Spacer(),
                      // Capture button (large)
                      GestureDetector(
                        onTap: _capturePhoto,
                        child: Container(
                          width: 70,
                          height: 70,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.5),
                              width: 4,
                            ),
                          ),
                          child: _isTakingPicture
                              ? const Padding(
                                  padding: EdgeInsets.all(18),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.black54,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      const Spacer(),
                      // Spacer for symmetry
                      const SizedBox(width: 60),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Semi-transparent circle button used in camera overlay.
class _CircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;
  final Color iconColor;
  final double size;
  final double iconSize;

  const _CircleButton({
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.iconColor = Colors.white,
    this.size = 44,
    this.iconSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: Colors.white.withValues(alpha: 0.2),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, color: iconColor, size: iconSize),
          ),
        ),
      ),
    );
  }
}
