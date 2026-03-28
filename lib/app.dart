import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_localizations.dart';
import 'providers/app_providers.dart';
import 'ocr/ocr_engine.dart';
import 'services/update_service.dart';
import 'views/camera_view.dart';
import 'views/crop_view.dart';
import 'views/confirm_crop_view.dart';
import 'views/processing_view.dart';
import 'views/result_view.dart';
import 'views/onboarding_view.dart'; // Used conditionally for onboarding flow

class KotenOCRApp extends ConsumerStatefulWidget {
  const KotenOCRApp({super.key});

  @override
  ConsumerState<KotenOCRApp> createState() => _KotenOCRAppState();
}

class _KotenOCRAppState extends ConsumerState<KotenOCRApp> {
  @override
  void initState() {
    super.initState();
    // Delay initialization to after the first frame to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(ocrEngineProvider).initialize();
      // Check for app updates (Android only, no-op on iOS)
      UpdateService.shared.checkForUpdate();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(appThemeProvider);
    return MaterialApp(
      title: 'KotenOCR',
      debugShowCheckedModeBanner: false,
      themeMode: theme == AppTheme.system
          ? ThemeMode.system
          : theme == AppTheme.dark
              ? ThemeMode.dark
              : ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue,
        brightness: Brightness.dark,
      ),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ja')],
      home: const MainScreen(),
    );
  }
}

class MainScreen extends ConsumerWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.watch(ocrEngineProvider);
    final appState = ref.watch(appStateProvider);
    final hasCompletedOnboarding = ref.watch(hasCompletedOnboardingProvider);
    final l10n = AppLocalizations.of(context)!;

    if (!hasCompletedOnboarding) {
      return const OnboardingView();
    }

    if (engine.state == OCREngineState.loading ||
        engine.state == OCREngineState.uninitialized) {
      return _buildLoadingScreen(engine, l10n);
    }
    if (engine.state == OCREngineState.error) {
      return _buildErrorScreen(engine.errorMessage ?? 'Unknown error', l10n);
    }

    switch (appState) {
      case AppState.camera:
        return const CameraView();
      case AppState.cropping:
        return const CropView();
      case AppState.confirmCrop:
        return const ConfirmCropView();
      case AppState.processing:
        return const ProcessingView();
      case AppState.result:
        return const ResultView();
    }
  }

  Widget _buildLoadingScreen(OCREngineNotifier engine, AppLocalizations l10n) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 20),
            Text(
              l10n.loadingModels,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 200,
              child: LinearProgressIndicator(value: engine.progress),
            ),
            const SizedBox(height: 8),
            Text(
              '${(engine.progress * 100).toInt()}%',
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorScreen(String message, AppLocalizations l10n) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.warning_amber, size: 48, color: Colors.amber),
            const SizedBox(height: 16),
            Text(
              l10n.initError,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
