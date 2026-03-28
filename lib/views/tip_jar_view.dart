import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../services/tip_jar_service.dart';

class TipJarView extends StatefulWidget {
  const TipJarView({super.key});

  @override
  State<TipJarView> createState() => _TipJarViewState();
}

class _TipJarViewState extends State<TipJarView> {
  final TipJarService _service = TipJarService();

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceChanged);
    _service.initialize();
  }

  void _onServiceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _service.removeListener(_onServiceChanged);
    _service.dispose();
    super.dispose();
  }

  static const _emojis = ['☕️', '🍵', '🎉'];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tipjarNavTitle),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        children: [
          // Header
          Text(
            l10n.tipjarTitle,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.tipjarDescription,
            style: TextStyle(color: theme.colorScheme.secondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),

          // Products
          if (_service.state == TipJarState.loading)
            const Center(child: CircularProgressIndicator())
          else if (_service.products.isEmpty &&
              _service.state != TipJarState.error)
            Center(
              child: Text(
                l10n.tipjarNoProducts,
                style: TextStyle(color: theme.colorScheme.secondary),
              ),
            )
          else
            ..._service.products.asMap().entries.map((entry) {
              final index = entry.key;
              final product = entry.value;
              final emoji = index < _emojis.length ? _emojis[index] : '💰';
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Text(emoji, style: const TextStyle(fontSize: 28)),
                  title: Text(product.title),
                  subtitle: Text(
                    product.description,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                  trailing: Text(
                    product.price,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  enabled: _service.state != TipJarState.purchasing,
                  onTap: () => _service.purchase(product),
                ),
              );
            }),

          const SizedBox(height: 16),

          // Success message
          if (_service.state == TipJarState.success) ...[
            const Icon(Icons.favorite, size: 32, color: Colors.pink),
            const SizedBox(height: 8),
            Text(
              l10n.tipjarThanks,
              style: theme.textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
          ],

          // Error message
          if (_service.state == TipJarState.error)
            Text(
              _service.errorMessage,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.error,
              ),
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }
}
