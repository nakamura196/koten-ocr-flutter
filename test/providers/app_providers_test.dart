import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:koten_ocr/providers/app_providers.dart';

void main() {
  group('AppState', () {
    test('has all expected states', () {
      expect(AppState.values, [
        AppState.camera,
        AppState.cropping,
        AppState.confirmCrop,
        AppState.processing,
        AppState.result,
      ]);
    });
  });

  group('AppTheme', () {
    test('has all expected themes', () {
      expect(AppTheme.values, [
        AppTheme.system,
        AppTheme.light,
        AppTheme.dark,
      ]);
    });
  });

  group('ProcessingTaskNotifier', () {
    test('initial state is false', () {
      final notifier = ProcessingTaskNotifier();
      // Access state via a container since StateNotifier.state is protected
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final state = container.read(processingTaskProvider);
      expect(state, false);
    });

    test('start sets state to true', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(processingTaskProvider.notifier).start();
      expect(container.read(processingTaskProvider), true);
    });

    test('cancel sets state to false', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(processingTaskProvider.notifier);
      notifier.start();
      expect(container.read(processingTaskProvider), true);
      notifier.cancel();
      expect(container.read(processingTaskProvider), false);
    });
  });

  group('State providers initial values', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    test('appStateProvider starts at camera', () {
      expect(container.read(appStateProvider), AppState.camera);
    });

    test('capturedImageProvider starts null', () {
      expect(container.read(capturedImageProvider), isNull);
    });

    test('preCropImageProvider starts null', () {
      expect(container.read(preCropImageProvider), isNull);
    });

    test('ocrResultProvider starts null', () {
      expect(container.read(ocrResultProvider), isNull);
    });

    test('editableDetectionsProvider starts empty', () {
      expect(container.read(editableDetectionsProvider), isEmpty);
    });

    test('selectedDetectionIndexProvider starts null', () {
      expect(container.read(selectedDetectionIndexProvider), isNull);
    });

    test('errorMessageProvider starts null', () {
      expect(container.read(errorMessageProvider), isNull);
    });

    test('translatedTextProvider starts null', () {
      expect(container.read(translatedTextProvider), isNull);
    });

    test('cameFromHistoryProvider starts false', () {
      expect(container.read(cameFromHistoryProvider), false);
    });

    test('currentHistoryItemIdProvider starts null', () {
      expect(container.read(currentHistoryItemIdProvider), isNull);
    });

    test('historyItemsProvider starts empty', () {
      expect(container.read(historyItemsProvider), isEmpty);
    });

    test('appThemeProvider starts as system', () {
      expect(container.read(appThemeProvider), AppTheme.system);
    });

    test('hasCompletedOnboardingProvider starts false', () {
      expect(container.read(hasCompletedOnboardingProvider), false);
    });

    test('saveToLibraryProvider starts false', () {
      expect(container.read(saveToLibraryProvider), false);
    });
  });

  group('State provider updates', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    test('appStateProvider transitions through states', () {
      for (final state in AppState.values) {
        container.read(appStateProvider.notifier).state = state;
        expect(container.read(appStateProvider), state);
      }
    });

    test('appThemeProvider can be changed', () {
      container.read(appThemeProvider.notifier).state = AppTheme.dark;
      expect(container.read(appThemeProvider), AppTheme.dark);
      container.read(appThemeProvider.notifier).state = AppTheme.light;
      expect(container.read(appThemeProvider), AppTheme.light);
    });
  });
}
