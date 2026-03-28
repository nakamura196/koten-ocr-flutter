import 'package:camera/camera.dart';

/// Thin wrapper around [CameraController] to enable testing.
class CameraService {
  CameraController? _controller;

  CameraController? get controller => _controller;
  bool get isInitialized => _controller?.value.isInitialized ?? false;

  Future<void> initialize() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) return;

    final backCamera = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );

    _controller = CameraController(
      backCamera,
      ResolutionPreset.high,
      enableAudio: false,
    );

    await _controller!.initialize();
    await _controller!.setFocusMode(FocusMode.auto);
  }

  Future<XFile?> takePicture() async {
    if (_controller == null) return null;
    final xFile = await _controller!.takePicture();
    // Reset focus mode so it doesn't stay locked after capture
    await _controller!.setFocusMode(FocusMode.auto);
    return xFile;
  }

  Future<void> setFlashMode(FlashMode mode) async {
    await _controller?.setFlashMode(mode);
  }

  Future<void> dispose() async {
    await _controller?.dispose();
    _controller = null;
  }
}
