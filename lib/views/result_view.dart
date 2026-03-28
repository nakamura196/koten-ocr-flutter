import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../l10n/app_localizations.dart';
import '../models/detection.dart';
import '../providers/app_providers.dart';
import 'package:share_plus/share_plus.dart';
import '../services/translation_service.dart';
import '../services/history_manager.dart';
import '../services/review_service.dart';
import 'settings_view.dart';

/// Full result display with detection box overlay, text list, and translation.
/// Ports the iOS ResultOverlayView + ContentView resultView section.
class ResultView extends ConsumerStatefulWidget {
  const ResultView({super.key});

  @override
  ConsumerState<ResultView> createState() => _ResultViewState();
}

class _ResultViewState extends ConsumerState<ResultView> {
  bool _showBoxes = true;
  bool _showCopied = false;
  int? _selectedIndex;
  int _selectedTab = 0; // 0 = OCR, 1 = Translation
  bool _isTranslating = false;
  String? _translationError;

  // Zoom & pan for image
  final TransformationController _transformController =
      TransformationController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _saveToHistory();
    });
  }

  Future<void> _saveToHistory() async {
    // Only save if this is a new OCR result (not from history)
    final cameFromHistory = ref.read(cameFromHistoryProvider);
    if (cameFromHistory) return;
    final currentHistoryId = ref.read(currentHistoryItemIdProvider);
    if (currentHistoryId != null) return; // Already saved

    final capturedImageFile = ref.read(capturedImageFileProvider);
    final detections = ref.read(editableDetectionsProvider);
    if (capturedImageFile == null || detections.isEmpty) return;

    try {
      final text = detections.map((d) => d.text).where((t) => t.isNotEmpty).join('\n');
      final imageBytes = await capturedImageFile.readAsBytes();
      final historyManager = ref.read(historyManagerProvider);
      final item = await historyManager.save(
        imageBytes: imageBytes,
        detections: detections,
        text: text,
      );
      if (mounted) {
        ref.read(currentHistoryItemIdProvider.notifier).state = item.id;
        debugPrint('History saved: ${item.id}');
        // Record OCR success for review prompt tracking
        ReviewService.shared.recordOCRSuccess();
      }
    } catch (e) {
      debugPrint('Failed to save history: $e');
    }
  }

  // Box overlay colors matching iOS
  static const List<Color> _boxColors = [
    Colors.red,
    Colors.green,
    Colors.blue,
    Colors.orange,
    Colors.purple,
    Colors.cyan,
    Colors.yellow,
    Colors.pink,
  ];

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final capturedImageFile = ref.watch(capturedImageFileProvider);
    final detections = ref.watch(editableDetectionsProvider);
    final preCropImage = ref.watch(preCropImageProvider);
    final cameFromHistory = ref.watch(cameFromHistoryProvider);
    final translatedText = ref.watch(translatedTextProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            _buildTopBar(
              context,
              theme,
              preCropImage: preCropImage,
              cameFromHistory: cameFromHistory,
            ),

            // Image with detection box overlay
            Expanded(
              flex: 3,
              child: _buildImageWithBoxes(
                capturedImageFile,
                detections,
                theme,
              ),
            ),

            // Controls row
            _buildControlsRow(detections, theme),

            // Tab picker (segmented control)
            _buildTabPicker(theme),

            const Divider(height: 1),

            // Tab content
            Expanded(
              flex: 4,
              child: _selectedTab == 0
                  ? _buildOCRTextList(detections, theme)
                  : _buildTranslationPanel(
                      detections, translatedText, theme),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Top bar
  // ---------------------------------------------------------------------------

  Widget _buildTopBar(
    BuildContext context,
    ThemeData theme, {
    File? preCropImage,
    required bool cameFromHistory,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: theme.colorScheme.surface.withValues(alpha: 0.8),
      child: Row(
        children: [
          // Back button
          TextButton.icon(
            onPressed: () {
              if (cameFromHistory) {
                _resetToCamera();
              } else {
                _backToConfirmCrop();
              }
            },
            icon: const Icon(Icons.chevron_left),
            label: Text(
              cameFromHistory
                  ? AppLocalizations.of(context)!.history
                  : AppLocalizations.of(context)!.back,
            ),
          ),
          const Spacer(),
          // Re-crop button (only if preCropImage exists and not from history)
          if (preCropImage != null && !cameFromHistory)
            TextButton.icon(
              onPressed: _reCrop,
              icon: const Icon(Icons.crop),
              label: Text(AppLocalizations.of(context)!.reCrop),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Image with box overlay
  // ---------------------------------------------------------------------------

  Widget _buildImageWithBoxes(
    File? capturedImageFile,
    List<Detection> detections,
    ThemeData theme,
  ) {
    if (capturedImageFile == null) {
      return Container(
        color: const Color(0xFF333333),
        child: const Center(
          child: Text(
            'No image', // TODO: Localize
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }

    return Container(
      color: const Color(0xFF333333),
      child: ClipRect(
        child: InteractiveViewer(
          transformationController: _transformController,
          minScale: 1.0,
          maxScale: 5.0,
          child: Stack(
            children: [
              // Base image
              Center(
                child: Image.file(
                  capturedImageFile,
                  fit: BoxFit.contain,
                ),
              ),
              // Box overlay
              if (_showBoxes)
                Center(
                  child: _BoxOverlay(
                    imageFile: capturedImageFile,
                    detections: detections,
                    selectedIndex: _selectedIndex,
                    boxColors: _boxColors,
                    onTapBox: (index) {
                      setState(() {
                        _selectedIndex =
                            _selectedIndex == index ? null : index;
                      });
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Controls row
  // ---------------------------------------------------------------------------

  Widget _buildControlsRow(List<Detection> detections, ThemeData theme) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          // Boxes toggle
          FilterChip(
            label: Text(l10n.boxesToggle),
            selected: _showBoxes,
            onSelected: (v) => setState(() => _showBoxes = v),
            avatar: Icon(
              Icons.check_box_outline_blank,
              size: 16,
              color: _showBoxes ? Colors.blue : Colors.grey,
            ),
            labelStyle: const TextStyle(fontSize: 12),
            visualDensity: VisualDensity.compact,
          ),
          const Spacer(),
          // Region count
          Text(
            '${detections.length} ${l10n.regions}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.secondary,
            ),
          ),
          const SizedBox(width: 8),
          // Copy button
          ActionChip(
            label: Text(
              _showCopied ? l10n.copied : l10n.copy,
              style: const TextStyle(fontSize: 12),
            ),
            avatar: Icon(
              _showCopied ? Icons.check : Icons.copy,
              size: 16,
            ),
            onPressed: () => _copyAllText(detections),
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: 8),
          // Export menu
          PopupMenuButton<String>(
            icon: const Icon(Icons.ios_share, size: 20),
            tooltip: 'Export', // TODO: Localize
            onSelected: (value) => _handleExport(value, detections),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'share_text',
                child: ListTile(
                  leading: const Icon(Icons.chat_bubble_outline),
                  title: Text(l10n.shareText),
                  dense: true,
                ),
              ),
              PopupMenuItem(
                value: 'export_txt',
                child: ListTile(
                  leading: const Icon(Icons.description),
                  title: Text(l10n.exportTxt),
                  dense: true,
                ),
              ),
              PopupMenuItem(
                value: 'export_pdf',
                child: ListTile(
                  leading: const Icon(Icons.picture_as_pdf),
                  title: Text(l10n.exportPdf),
                  dense: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab picker
  // ---------------------------------------------------------------------------

  Widget _buildTabPicker(ThemeData theme) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: SegmentedButton<int>(
        segments: [
          ButtonSegment(
            value: 0,
            label: Text(l10n.tabOcr),
          ),
          ButtonSegment(
            value: 1,
            label: Text(l10n.tabTranslation),
          ),
        ],
        selected: {_selectedTab},
        onSelectionChanged: (selected) {
          setState(() => _selectedTab = selected.first);
        },
        style: SegmentedButton.styleFrom(
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // OCR text list
  // ---------------------------------------------------------------------------

  Widget _buildOCRTextList(List<Detection> detections, ThemeData theme) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      itemCount: detections.length,
      itemBuilder: (context, index) {
        final det = detections[index];
        final isSelected = _selectedIndex == index;
        final color = _boxColors[index % _boxColors.length];

        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedIndex = _selectedIndex == index ? null : index;
            });
          },
          onLongPress: () => _showEditDialog(index, det),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 1),
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              color: isSelected
                  ? color.withValues(alpha: 0.2)
                  : Colors.transparent,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    '${index + 1}',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontFamily: 'monospace',
                      color: isSelected
                          ? color
                          : theme.colorScheme.secondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    det.text.isEmpty ? '---' : det.text,
                    style: TextStyle(
                      fontSize: 16,
                      color: det.text.isEmpty
                          ? theme.colorScheme.secondary
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Translation panel
  // ---------------------------------------------------------------------------

  Widget _buildTranslationPanel(
    List<Detection> detections,
    String? translatedText,
    ThemeData theme,
  ) {
    final l10n = AppLocalizations.of(context)!;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          if (translatedText != null && translatedText.isNotEmpty) ...[
            // Retranslate + copy row
            Row(
              children: [
                ActionChip(
                  label: Text(l10n.retranslateButton),
                  avatar: const Icon(Icons.refresh, size: 16),
                  onPressed: _isTranslating
                      ? null
                      : () => _startTranslation(detections),
                  visualDensity: VisualDensity.compact,
                ),
                const Spacer(),
                ActionChip(
                  label: Text(l10n.copy),
                  avatar: const Icon(Icons.copy, size: 16),
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(text: translatedText),
                    );
                  },
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Translated text
            SizedBox(
              width: double.infinity,
              child: SelectableText(
                translatedText,
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ],

          if (_isTranslating) ...[
            const SizedBox(height: 40),
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              l10n.translating,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.secondary,
              ),
            ),
            const SizedBox(height: 40),
          ],

          if (_translationError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                _translationError!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ),

          if (translatedText == null && !_isTranslating) ...[
            const SizedBox(height: 40),
            Icon(
              Icons.menu_book,
              size: 36,
              color: theme.colorScheme.secondary,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.translationEmpty,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.secondary,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _startTranslation(detections),
              icon: const Icon(Icons.auto_awesome),
              label: Text(l10n.translateButton),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  void _backToConfirmCrop() {
    // Return to confirm crop screen so user can try different OCR mode
    final capturedFile = ref.read(capturedImageFileProvider);
    ref.read(ocrResultProvider.notifier).state = null;
    ref.read(editableDetectionsProvider.notifier).state = [];
    ref.read(selectedDetectionIndexProvider.notifier).state = null;
    ref.read(translatedTextProvider.notifier).state = null;
    ref.read(capturedImageProvider.notifier).state = null;
    // Restore the image for confirm crop view
    if (capturedFile != null) {
      ref.read(croppedPreviewProvider.notifier).state = capturedFile;
    }
    ref.read(appStateProvider.notifier).state = AppState.confirmCrop;
  }

  void _resetToCamera() {
    ref.read(appStateProvider.notifier).state = AppState.camera;
    ref.read(capturedImageProvider.notifier).state = null;
    ref.read(capturedImageFileProvider.notifier).state = null;
    ref.read(ocrResultProvider.notifier).state = null;
    ref.read(editableDetectionsProvider.notifier).state = [];
    ref.read(selectedDetectionIndexProvider.notifier).state = null;
    ref.read(preCropImageProvider.notifier).state = null;
    ref.read(croppedPreviewProvider.notifier).state = null;
    ref.read(translatedTextProvider.notifier).state = null;
    ref.read(cameFromHistoryProvider.notifier).state = false;
    ref.read(currentHistoryItemIdProvider.notifier).state = null;
    ref.read(errorMessageProvider.notifier).state = null;
  }

  void _reCrop() {
    ref.read(capturedImageProvider.notifier).state = null;
    ref.read(capturedImageFileProvider.notifier).state = null;
    ref.read(ocrResultProvider.notifier).state = null;
    ref.read(editableDetectionsProvider.notifier).state = [];
    ref.read(selectedDetectionIndexProvider.notifier).state = null;
    ref.read(translatedTextProvider.notifier).state = null;
    ref.read(appStateProvider.notifier).state = AppState.cropping;
  }

  String _combinedText(List<Detection> detections) {
    return detections
        .map((d) => d.text)
        .where((t) => t.isNotEmpty)
        .join('\n');
  }

  void _copyAllText(List<Detection> detections) {
    Clipboard.setData(ClipboardData(text: _combinedText(detections)));
    setState(() => _showCopied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _showCopied = false);
    });
  }

  void _handleExport(String action, List<Detection> detections) {
    final combinedText = _combinedText(detections);
    switch (action) {
      case 'share_text':
        Share.share(combinedText);
        break;
      case 'export_txt':
        Share.share(combinedText, subject: 'KotenOCR.txt');
        break;
      case 'export_pdf':
        // TODO: Export as PDF and share/print
        break;
    }
  }

  void _showEditDialog(int index, Detection detection) {
    final controller = TextEditingController(text: detection.text);
    final l10n = AppLocalizations.of(context)!;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.editDetectionTitle),
        content: TextField(
          controller: controller,
          maxLines: null,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
          ),
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.editCancel),
          ),
          FilledButton(
            onPressed: () {
              final detections = ref.read(editableDetectionsProvider);
              if (index < detections.length) {
                final updated = List<Detection>.from(detections);
                updated[index].text = controller.text;
                ref.read(editableDetectionsProvider.notifier).state =
                    updated;
              }
              Navigator.pop(dialogContext);
            },
            child: Text(l10n.editSave),
          ),
        ],
      ),
    ).then((_) => controller.dispose());
  }

  Future<void> _startTranslation(List<Detection> detections) async {
    final text = _combinedText(detections);
    if (text.isEmpty) return;

    // Check API key
    final service = ref.read(translationServiceProvider);
    final apiKey = await service.getAPIKey();
    if (apiKey == null || apiKey.isEmpty) {
      _showApiKeyAlert();
      return;
    }

    setState(() {
      _isTranslating = true;
      _translationError = null;
    });

    try {
      final result = await service.translate(text);
      if (mounted) {
        ref.read(translatedTextProvider.notifier).state = result;
        setState(() => _isTranslating = false);

        // Update history item if applicable
        final historyId = ref.read(currentHistoryItemIdProvider);
        if (historyId != null) {
          await HistoryManager.shared
              .updateTranslation(historyId, result);
        }
      }
    } on TranslationException catch (e) {
      if (mounted) {
        setState(() {
          _translationError = e.toString();
          _isTranslating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _translationError = e.toString();
          _isTranslating = false;
        });
      }
    }
  }

  void _showApiKeyAlert() {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.translationNoKeyTitle),
        content: Text(
          l10n.translationNoKeyMessage,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (ctx) => const SettingsView(),
              );
            },
            child: Text(l10n.translationOpenSettings),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Box Overlay Widget
// =============================================================================

/// Renders colored rectangle overlays on the image for each detection.
class _BoxOverlay extends StatelessWidget {
  final File imageFile;
  final List<Detection> detections;
  final int? selectedIndex;
  final List<Color> boxColors;
  final ValueChanged<int> onTapBox;

  const _BoxOverlay({
    required this.imageFile,
    required this.detections,
    required this.selectedIndex,
    required this.boxColors,
    required this.onTapBox,
  });

  @override
  Widget build(BuildContext context) {
    // Use a LayoutBuilder + FutureBuilder to get the decoded image dimensions
    // and scale detection boxes to the rendered image size.
    return FutureBuilder<Size>(
      future: _getImageSize(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();
        final imageSize = snapshot.data!;

        return LayoutBuilder(
          builder: (context, constraints) {
            final containerSize =
                Size(constraints.maxWidth, constraints.maxHeight);
            final scaleX = containerSize.width / imageSize.width;
            final scaleY = containerSize.height / imageSize.height;
            final scale =
                scaleX < scaleY ? scaleX : scaleY;
            final renderedW = imageSize.width * scale;
            final renderedH = imageSize.height * scale;
            final offsetX = (containerSize.width - renderedW) / 2;
            final offsetY = (containerSize.height - renderedH) / 2;

            return Stack(
              children: List.generate(detections.length, (index) {
                final det = detections[index];
                final box = det.box;
                final x1 = box[0] * scale + offsetX;
                final y1 = box[1] * scale + offsetY;
                final w = (box[2] - box[0]) * scale;
                final h = (box[3] - box[1]) * scale;
                final isSelected = selectedIndex == index;
                final color = boxColors[index % boxColors.length];

                return Positioned(
                  left: x1,
                  top: y1,
                  width: w,
                  height: h,
                  child: GestureDetector(
                    onTap: () => onTapBox(index),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: color,
                          width: isSelected ? 3 : 1,
                        ),
                        color: color.withValues(
                          alpha: isSelected ? 0.35 : 0.1,
                        ),
                      ),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 1,
                          ),
                          color: color.withValues(alpha: 0.85),
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        );
      },
    );
  }

  Future<Size> _getImageSize() async {
    final data = await imageFile.readAsBytes();
    final image = await decodeImageFromList(data);
    return Size(image.width.toDouble(), image.height.toDouble());
  }
}
