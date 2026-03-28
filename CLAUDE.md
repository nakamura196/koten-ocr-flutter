# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

KotenOCR Flutter — Cross-platform (iOS/Android) app for OCR of classical Japanese texts (くずし字/kuzushiji). Flutter port of [koten-ocr-ios](../koten-ocr-ios/). Uses ONNX Runtime to run NDL古典籍OCR-Lite models entirely on-device. No internet required for core OCR.

- **Bundle ID**: `com.nakamura196.kotenocr` (iOS) / `com.nakamura196.kotenocr` (Android)
- **Min SDK**: iOS 16.0+ / Android API 26+
- **Framework**: Flutter 3.x, Dart 3.x
- **State Management**: Riverpod 2.x

## Build Commands

```bash
# Initial setup: download ONNX models (~80MB) + YAML configs
./setup.sh

# Install dependencies
flutter pub get

# Run on iOS simulator
flutter run -d ios

# Run on Android emulator
flutter run -d android

# Build iOS release
flutter build ios --release

# Build Android release
flutter build appbundle --release

# Generate localization files
flutter gen-l10n

# Run tests
flutter test
```

No linter beyond default `flutter_lints`.

## Architecture

### OCR Pipeline (lib/ocr/)

The core processing flow in `OCREngine.process()`:

1. **Detection** — `RTMDetector` runs RTMDet-S model (1024×1024 input) to find text bounding boxes
2. **Recognition** — `PARSeqRecognizer` runs PARSeq-Tiny (384×32 input) on each detected box, using NDLmoji.yaml charset (7141 characters). Supports vertical text via 90° CCW rotation
3. **Reading Order** — `ReadingOrderProcessor` applies block_xy_cut algorithm to order detections for Japanese text layout (right-to-left columns)

`OCREngine` exposes state via Riverpod providers: `uninitialized` → `loading` → `ready` / `error`. Models load asynchronously at app start.

### Detection (RTMDet-S) — `rtm_detector.dart`

- **Model**: `rtmdet-s-1280x1280.onnx` (~40MB)
- **Input**: `[1, 3, 1024, 1024]` NCHW, Float32
- **Preprocessing**:
  - Aspect-ratio-preserving resize to 1024×1024 with black padding (letterbox)
  - BGR channel order
  - ImageNet normalization: mean=[103.53, 116.28, 123.675], std=[57.375, 57.12, 58.395]
- **Output**: `dets` [1, N, 5] (x1, y1, x2, y2, score) + `labels` [1, N]
- **Postprocessing**:
  - Score threshold filtering (default 0.3, from ndl.yaml)
  - Scale coordinates back to original image dimensions
  - 2% vertical padding on bounding boxes
  - Max detections clamping (default 100)
  - NMS is integrated in the ONNX graph

### Recognition (PARSeq-Tiny) — `parseq_recognizer.dart`

- **Model**: `parseq-ndl-32x384-tiny-10.onnx` (~38MB)
- **Input**: `[1, 3, 32, 384]` NCHW, Float32
- **Preprocessing**:
  - Crop detected region from original image
  - Vertical text: if height > width, rotate 90° CCW
  - Aspect-ratio-preserving resize to 384×32
  - Normalization: `pixel / 255.0 * 2.0 - 1.0` (range [-1, 1])
  - RGB channel order
- **Output**: Logits [1, 101, 7142]
- **Decoding**:
  - Greedy argmax per timestep
  - EOS token at index 0 stops recognition
  - Charset from NDLmoji.yaml (7141 characters)

### Reading Order (block_xy_cut) — `reading_order.dart`

- Recursive horizontal/vertical partitioning into blocks
- 2D mesh coverage tracking
- Japanese layout: right-to-left column ordering, top-to-bottom within columns
- Depth-first tree traversal for final ordering

### App State Machine

`AppState` enum drives the main UI flow:
```
camera → cropping → confirmCrop → processing → result
```
- `camera` — CameraView + image picker
- `cropping` — CropView with drag handles
- `confirmCrop` — Preview before OCR with re-crop option
- `processing` — Shows progress, cancellable
- `result` — ResultView with box overlay, text editing, export, translation

### Translation (lib/services/translation_service.dart)

`TranslationService` supports:
- **Cloud APIs**: OpenAI-compatible endpoints (OpenAI, OpenRouter, custom URL)
- API keys stored securely via `flutter_secure_storage`

Translation levels:
- **General** (一般向け): Simple modern translation + brief commentary
- **Student** (学生向け): Accurate translation + vocabulary notes + context
- **Researcher** (研究者向け): Literal translation + detailed glossary + analysis

### Key Data Models (lib/models/)

- `Detection` — `box` (List<int> [x1,y1,x2,y2]), `score`, `classId`, `className`, `text`, `id`
- `OCRResult` — `detections` (List<Detection>), `text` (String)
- `HistoryItem` — `id`, `date`, `text`, `detections`, `imageFileName`, `translatedText`

### Export (PDF / TXT)

- **TXT**: Plain text, readings joined by `\n`
- **PDF**: Page 1 = original image scaled to A4; Page 2+ = recognized text (14pt)

## Dependencies

| Package | Version | Purpose |
|---------|---------|---------|
| `flutter_onnxruntime` | ^1.6.3 | ONNX Runtime inference |
| `camera` | ^0.11.x | Camera preview & capture |
| `image_picker` | ^1.1.x | Gallery image selection |
| `image_cropper` | ^8.0.x | Image cropping UI |
| `flutter_riverpod` | ^2.x | State management |
| `shared_preferences` | latest | App settings |
| `flutter_secure_storage` | latest | API key storage |
| `in_app_purchase` | ^3.x | Tip jar |
| `http` | ^1.x | Translation API calls |
| `intl` | latest | Localization |
| `pdf` | latest | PDF generation |
| `printing` | latest | PDF preview & sharing |
| `image` | latest | Image manipulation (resize, rotate, crop) |
| `yaml` | latest | Parse ndl.yaml / NDLmoji.yaml |
| `path_provider` | latest | App document directories |

## Directory Structure

```
koten-ocr-flutter/
├── CLAUDE.md
├── todo.md
├── pubspec.yaml
├── setup.sh                    # Download ONNX models + YAML configs
├── assets/
│   └── models/                 # .onnx, .yaml (gitignored)
├── lib/
│   ├── main.dart               # Entry point
│   ├── app.dart                # MaterialApp + router
│   ├── ocr/
│   │   ├── ocr_engine.dart     # Pipeline orchestrator
│   │   ├── rtm_detector.dart   # RTMDet-S detection
│   │   ├── parseq_recognizer.dart  # PARSeq recognition
│   │   └── reading_order.dart  # Block XY-cut ordering
│   ├── models/
│   │   ├── detection.dart      # Detection data class
│   │   └── ocr_result.dart     # OCRResult data class
│   ├── views/
│   │   ├── camera_view.dart
│   │   ├── crop_view.dart
│   │   ├── confirm_crop_view.dart
│   │   ├── processing_view.dart
│   │   ├── result_view.dart
│   │   ├── settings_view.dart
│   │   ├── history_view.dart
│   │   └── onboarding_view.dart
│   ├── services/
│   │   ├── translation_service.dart
│   │   ├── history_manager.dart
│   │   └── keychain_helper.dart
│   ├── providers/
│   │   └── app_providers.dart  # Riverpod providers
│   └── l10n/
│       ├── app_en.arb
│       └── app_ja.arb
└── test/
    ├── models/
    │   ├── detection_test.dart
    │   └── history_item_test.dart
    ├── ocr/
    │   ├── reading_order_test.dart
    │   ├── rtm_detector_test.dart
    │   └── parseq_recognizer_test.dart
    ├── providers/
    │   └── app_providers_test.dart
    └── services/
        ├── camera_service_test.dart
        └── translation_service_test.dart
```

## ONNX Models (gitignored)

Downloaded via `setup.sh` to `assets/models/`:
- `rtmdet-s-1280x1280.onnx` (~40MB) — detection
- `parseq-ndl-32x384-tiny-10.onnx` (~38MB) — recognition
- `ndl.yaml` — model config (thresholds, max_detections)
- `NDLmoji.yaml` — character set (7141 characters)

Source: https://github.com/ndl-lab/ndlkotenocr-lite

## Localization

Two languages: Japanese (`app_ja.arb`) and English (`app_en.arb`). Uses Flutter's built-in `flutter_localizations` + `intl` with ARB files. Run `flutter gen-l10n` after modifying ARB files.

## Key Differences from iOS Version

1. **No Apple Foundation Models** — Cloud-only translation (OpenAI/OpenRouter/custom)
2. **Image processing** — Uses `image` package instead of CoreGraphics/Accelerate
3. **State management** — Riverpod instead of @Observable/@State
4. **Camera** — `camera` package instead of AVFoundation
5. **Crop** — `image_cropper` package instead of custom SwiftUI CropView
6. **Keychain** — `flutter_secure_storage` instead of Security framework
7. **In-app purchase** — `in_app_purchase` package instead of StoreKit 2
