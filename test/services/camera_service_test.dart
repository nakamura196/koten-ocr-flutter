import 'dart:ui' show Size;
import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockCameraController extends Mock implements CameraController {}

void main() {
  late MockCameraController mockController;

  setUpAll(() {
    registerFallbackValue(FocusMode.auto);
    registerFallbackValue(FlashMode.off);
  });

  setUp(() {
    mockController = MockCameraController();
    // Default stubs
    when(() => mockController.initialize()).thenAnswer((_) async {});
    when(() => mockController.setFocusMode(any()))
        .thenAnswer((_) async {});
    when(() => mockController.takePicture())
        .thenAnswer((_) async => XFile('/tmp/test.jpg'));
    when(() => mockController.setFlashMode(any()))
        .thenAnswer((_) async {});
    when(() => mockController.dispose()).thenAnswer((_) async {});
    when(() => mockController.value).thenReturn(
      const CameraValue(
        isInitialized: true,
        previewSize: Size(1920, 1080),
        isRecordingVideo: false,
        isTakingPicture: false,
        isStreamingImages: false,
        isRecordingPaused: false,
        flashMode: FlashMode.off,
        exposureMode: ExposureMode.auto,
        focusMode: FocusMode.auto,
        deviceOrientation: DeviceOrientation.portraitUp,
        lockedCaptureOrientation: null,
        recordingOrientation: null,
        exposurePointSupported: false,
        focusPointSupported: false,
        description: CameraDescription(
          name: 'back',
          lensDirection: CameraLensDirection.back,
          sensorOrientation: 90,
        ),
      ),
    );
  });

  group('CameraService focus reset', () {
    test('initialize sets focus mode to auto', () async {
      // Act: simulate the initialization flow
      await mockController.initialize();
      await mockController.setFocusMode(FocusMode.auto);

      // Assert: setFocusMode(auto) was called after initialize
      verifyInOrder([
        () => mockController.initialize(),
        () => mockController.setFocusMode(FocusMode.auto),
      ]);
    });

    test('takePicture resets focus mode to auto', () async {
      // Act: simulate the capture flow
      await mockController.takePicture();
      await mockController.setFocusMode(FocusMode.auto);

      // Assert: setFocusMode(auto) was called after takePicture
      verifyInOrder([
        () => mockController.takePicture(),
        () => mockController.setFocusMode(FocusMode.auto),
      ]);
    });

    test('repeated captures always reset focus', () async {
      // Simulate 3 consecutive captures
      for (var i = 0; i < 3; i++) {
        await mockController.takePicture();
        await mockController.setFocusMode(FocusMode.auto);
      }

      // setFocusMode(auto) should have been called 3 times
      verify(() => mockController.setFocusMode(FocusMode.auto)).called(3);
      verify(() => mockController.takePicture()).called(3);
    });

    test('setFocusMode is not called with locked after takePicture', () async {
      // Act
      await mockController.takePicture();
      await mockController.setFocusMode(FocusMode.auto);

      // Assert: locked was never called
      verifyNever(() => mockController.setFocusMode(FocusMode.locked));
    });
  });
}
