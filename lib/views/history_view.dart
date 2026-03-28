import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_providers.dart';
import '../services/history_manager.dart';

/// History list view showing past scan results.
/// Ports the iOS HistoryListView.
class HistoryView extends ConsumerStatefulWidget {
  const HistoryView({super.key});

  @override
  ConsumerState<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends ConsumerState<HistoryView> {
  List<HistoryItem> _items = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    await HistoryManager.shared.loadItems();
    if (mounted) {
      setState(() {
        _items = HistoryManager.shared.items;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('履歴'), // TODO: Localize
        centerTitle: true,
        leading: _items.isNotEmpty
            ? TextButton(
                onPressed: () => _confirmDeleteAll(context),
                child: const Text(
                  'Delete All', // TODO: Localize
                  style: TextStyle(color: Colors.red, fontSize: 13),
                ),
              )
            : const SizedBox.shrink(),
        leadingWidth: 100,
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
            tooltip: 'Close', // TODO: Localize
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? _buildEmptyState(theme)
              : _buildHistoryList(context, theme),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.access_time,
            size: 48,
            color: theme.colorScheme.secondary,
          ),
          const SizedBox(height: 16),
          Text(
            'No scan history yet', // TODO: Localize
            style: TextStyle(
              color: theme.colorScheme.secondary,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList(BuildContext context, ThemeData theme) {
    return ListView.builder(
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final item = _items[index];
        return _HistoryListTile(
          item: item,
          theme: theme,
          onTap: () => _loadHistoryItem(context, item),
          onDelete: () => _deleteItem(item),
        );
      },
    );
  }

  Future<void> _loadHistoryItem(
    BuildContext context,
    HistoryItem item,
  ) async {
    // Load image file path
    final imagePath = await HistoryManager.shared.imagePath(item);
    final imageFile = File(imagePath);
    if (!await imageFile.exists()) return;

    // Load history item into state and navigate to result
    ref.read(capturedImageFileProvider.notifier).state = imageFile;
    ref.read(editableDetectionsProvider.notifier).state = item.detections;
    ref.read(ocrResultProvider.notifier).state = null;
    ref.read(selectedDetectionIndexProvider.notifier).state = null;
    ref.read(currentHistoryItemIdProvider.notifier).state = item.id;
    ref.read(translatedTextProvider.notifier).state = item.translatedText;
    ref.read(cameFromHistoryProvider.notifier).state = true;
    ref.read(appStateProvider.notifier).state = AppState.result;

    if (mounted) Navigator.pop(context);
  }

  Future<void> _deleteItem(HistoryItem item) async {
    await HistoryManager.shared.deleteItem(item);
    if (mounted) {
      setState(() {
        _items = HistoryManager.shared.items;
      });
    }
  }

  void _confirmDeleteAll(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete All History'), // TODO: Localize
        content: const Text(
          'Are you sure you want to delete all scan history? This cannot be undone.', // TODO: Localize
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'), // TODO: Localize
          ),
          TextButton(
            onPressed: () async {
              await HistoryManager.shared.deleteAll();
              if (mounted) {
                setState(() {
                  _items = HistoryManager.shared.items;
                });
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete All'), // TODO: Localize
          ),
        ],
      ),
    );
  }
}

/// Individual history list tile.
class _HistoryListTile extends StatelessWidget {
  final HistoryItem item;
  final ThemeData theme;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _HistoryListTile({
    required this.item,
    required this.theme,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: HistoryManager.shared.imagePath(item),
      builder: (context, snapshot) {
        final imagePath = snapshot.data;

        return ListTile(
          onTap: onTap,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: _buildThumbnail(imagePath),
          title: Text(
            item.text.length > 50
                ? item.text
                    .substring(0, 50)
                    .replaceAll('\n', ' ')
                : item.text.replaceAll('\n', ' '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                _formatDate(item.date),
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.secondary,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Text(
                    '${item.detections.length} regions', // TODO: Localize
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                  if (item.translatedText != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: const Text(
                        '翻訳済', // TODO: Localize
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.blue,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline,
                color: Colors.red, size: 20),
            onPressed: onDelete,
            tooltip: 'Delete', // TODO: Localize
          ),
        );
      },
    );
  }

  Widget _buildThumbnail(String? imagePath) {
    if (imagePath != null) {
      final file = File(imagePath);
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 56,
          height: 56,
          child: Image.file(
            file,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _placeholderThumbnail(),
          ),
        ),
      );
    }
    return _placeholderThumbnail();
  }

  Widget _placeholderThumbnail() {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: theme.colorScheme.secondary.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        Icons.description,
        color: theme.colorScheme.secondary,
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }
}
