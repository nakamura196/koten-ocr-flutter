import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_providers.dart';
import '../services/translation_service.dart';
import 'tip_jar_view.dart';

/// Settings screen ported from iOS SettingsView + TranslationSettingsView.
/// Includes about, translation API, camera, theme, language, licenses, and links.
class SettingsView extends ConsumerStatefulWidget {
  const SettingsView({super.key});

  @override
  ConsumerState<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends ConsumerState<SettingsView> {
  // Translation settings state
  String _apiKey = '';
  String _apiEndpoint = '';
  String _apiModel = '';
  APIProvider _selectedProvider = APIProvider.openrouter;
  TranslationLevel _translationLevel = TranslationLevel.general;
  TargetLanguage _targetLanguage = TargetLanguage.japanese;
  bool _showSaved = false;
  bool _localAIAvailable = false;

  @override
  void initState() {
    super.initState();
    _loadTranslationSettings();
    _checkLocalAI();
  }

  Future<void> _checkLocalAI() async {
    final available = await TranslationService.shared.isLocalAIAvailable();
    if (mounted) setState(() => _localAIAvailable = available);
  }

  Future<void> _loadTranslationSettings() async {
    final service = TranslationService.shared;
    await service.loadSettings();
    final key = await service.getAPIKey();
    if (mounted) {
      setState(() {
        _apiKey = key ?? '';
        _apiEndpoint = service.endpoint;
        _apiModel = service.model;
        _selectedProvider = service.provider;
        _translationLevel = service.level;
        _targetLanguage = service.targetLanguage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appTheme = ref.watch(appThemeProvider);
    final appLanguage = ref.watch(appLanguageProvider);
    final saveToLibrary = ref.watch(saveToLibraryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('設定'), // TODO: Localize
        centerTitle: true,
        leading: const SizedBox.shrink(),
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
            tooltip: 'Close', // TODO: Localize
          ),
        ],
      ),
      body: ListView(
        children: [
          // ---------------------------------------------------------------
          // About section
          // ---------------------------------------------------------------
          const _SectionHeader(title: 'About'), // TODO: Localize
          ListTile(
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 48,
                height: 48,
                color: theme.colorScheme.primaryContainer,
                child: Icon(
                  Icons.document_scanner,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            title: const Text(
              'KotenOCR',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              'バージョン 1.0.0 (1)', // TODO: Localize, use PackageInfo
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.secondary,
              ),
            ),
          ),
          const Divider(),

          // ---------------------------------------------------------------
          // Translation API section
          // ---------------------------------------------------------------
          const _SectionHeader(title: '現代語訳'), // TODO: Localize
          _buildTranslationSection(theme),
          const Divider(),

          // ---------------------------------------------------------------
          // Camera section
          // ---------------------------------------------------------------
          const _SectionHeader(title: 'Camera'), // TODO: Localize
          SwitchListTile(
            title: const Text(
              'Save to Photo Library', // TODO: Localize
            ),
            value: saveToLibrary,
            onChanged: (v) {
              ref.read(saveToLibraryProvider.notifier).state = v;
            },
          ),
          const Divider(),

          // ---------------------------------------------------------------
          // Support / Tip Jar section
          // ---------------------------------------------------------------
          const _SectionHeader(title: 'Support'), // TODO: Localize
          ListTile(
            leading: const Icon(Icons.favorite_outline),
            title: const Text('Support Us'), // TODO: Localize
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const TipJarView(),
                ),
              );
            },
          ),
          const Divider(),

          // ---------------------------------------------------------------
          // Theme section
          // ---------------------------------------------------------------
          const _SectionHeader(title: 'Appearance'), // TODO: Localize
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SegmentedButton<AppTheme>(
              segments: const [
                ButtonSegment(
                  value: AppTheme.system,
                  label: Text('System'), // TODO: Localize
                ),
                ButtonSegment(
                  value: AppTheme.light,
                  label: Text('Light'), // TODO: Localize
                ),
                ButtonSegment(
                  value: AppTheme.dark,
                  label: Text('Dark'), // TODO: Localize
                ),
              ],
              selected: {appTheme},
              onSelectionChanged: (selected) {
                ref.read(appThemeProvider.notifier).state = selected.first;
              },
            ),
          ),
          const Divider(),

          // ---------------------------------------------------------------
          // Language section
          // ---------------------------------------------------------------
          const _SectionHeader(title: 'Language'), // TODO: Localize
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'system',
                  label: Text('System'), // TODO: Localize
                ),
                ButtonSegment(
                  value: 'ja',
                  label: Text('日本語'),
                ),
                ButtonSegment(
                  value: 'en',
                  label: Text('English'),
                ),
              ],
              selected: {appLanguage},
              onSelectionChanged: (selected) {
                ref.read(appLanguageProvider.notifier).state =
                    selected.first;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Please restart the app to apply the language change.', // TODO: Localize
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(),

          // ---------------------------------------------------------------
          // Licenses section
          // ---------------------------------------------------------------
          const _SectionHeader(title: 'ライセンス'), // TODO: Localize
          ListTile(
            title: const Text('NDL古典籍OCR-Lite'),
            subtitle: Text(
              'CC-BY-4.0 — 国立国会図書館',
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.secondary,
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showLicenseDetail(
              context,
              title: 'NDL古典籍OCR-Lite',
              copyright: '© 国立国会図書館 (National Diet Library)',
              license:
                  'Creative Commons Attribution 4.0 International (CC-BY-4.0)',
              url: 'https://github.com/ndl-lab/ndlkotenocr-lite',
              fullText: _ccby4FullText,
            ),
          ),
          ListTile(
            title: const Text('ONNX Runtime'),
            subtitle: Text(
              'MIT License — Microsoft',
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.secondary,
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showLicenseDetail(
              context,
              title: 'ONNX Runtime',
              copyright: '© Microsoft Corporation',
              license: 'MIT License',
              url: 'https://github.com/microsoft/onnxruntime',
              fullText: _mitFullText,
            ),
          ),
          const Divider(),

          // ---------------------------------------------------------------
          // Links section
          // ---------------------------------------------------------------
          const _SectionHeader(title: 'リンク'), // TODO: Localize
          ListTile(
            title: const Text('NDL Lab GitHub'),
            trailing: const Icon(Icons.open_in_new),
            onTap: () {
              // TODO: Launch URL https://github.com/ndl-lab/ndlkotenocr-lite
            },
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Translation settings section (inline, matching iOS TranslationSettingsView)
  // ---------------------------------------------------------------------------

  Widget _buildTranslationSection(ThemeData theme) {
    final isLocalAI = _selectedProvider == APIProvider.localAI;
    final isCustom = _selectedProvider == APIProvider.custom;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Target language
        ListTile(
          title: const Text('翻訳先言語'), // TODO: Localize
          trailing: DropdownButton<TargetLanguage>(
            value: _targetLanguage,
            underline: const SizedBox.shrink(),
            onChanged: (v) {
              if (v == null) return;
              setState(() => _targetLanguage = v);
              TranslationService.shared.targetLanguage = v;
              TranslationService.shared.saveSettings();
            },
            items: TargetLanguage.values.map((lang) {
              return DropdownMenuItem(
                value: lang,
                child: Text(_targetLanguageDisplayName(lang)),
              );
            }).toList(),
          ),
        ),

        // Translation level
        ListTile(
          title: const Text('解説レベル'), // TODO: Localize
          trailing: DropdownButton<TranslationLevel>(
            value: _translationLevel,
            underline: const SizedBox.shrink(),
            onChanged: (v) {
              if (v == null) return;
              setState(() => _translationLevel = v);
              TranslationService.shared.level = v;
              TranslationService.shared.saveSettings();
            },
            items: TranslationLevel.values.map((level) {
              return DropdownMenuItem(
                value: level,
                child: Text(_translationLevelDisplayName(level)),
              );
            }).toList(),
          ),
        ),

        // Translation level description
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            _translationLevelDescription(_translationLevel),
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.secondary,
            ),
          ),
        ),

        const SizedBox(height: 8),

        // API Provider picker
        ListTile(
          title: const Text('プロバイダー'), // TODO: Localize
          trailing: DropdownButton<APIProvider>(
            value: _selectedProvider,
            underline: const SizedBox.shrink(),
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _selectedProvider = v;
                if (v != APIProvider.custom) {
                  _apiEndpoint = _providerEndpoint(v);
                  _apiModel = _providerDefaultModel(v);
                }
              });
              TranslationService.shared.provider = v;
              TranslationService.shared.saveSettings();
            },
            items: APIProvider.values
                .where((p) => p != APIProvider.localAI || _localAIAvailable)
                .map((p) {
              return DropdownMenuItem(
                value: p,
                child: Text(_providerDisplayName(p)),
              );
            }).toList(),
          ),
        ),

        // Local AI info
        if (isLocalAI)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green, size: 18),
                const SizedBox(width: 8),
                Text(
                  'Apple Foundation Modelsを使用（APIキー不要）',
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.colorScheme.secondary,
                  ),
                ),
              ],
            ),
          ),

        // API Key
        if (!isLocalAI) Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'APIキー', // TODO: Localize
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.secondary,
                ),
              ),
              const SizedBox(height: 4),
              TextField(
                obscureText: true,
                decoration: const InputDecoration(
                  hintText: 'sk-...',
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 14,
                ),
                controller: TextEditingController(text: _apiKey),
                onChanged: (v) => _apiKey = v,
              ),
            ],
          ),
        ),

        // Endpoint URL (for custom)
        if (isCustom)
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'エンドポイント', // TODO: Localize
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: 4),
                TextField(
                  decoration: const InputDecoration(
                    hintText:
                        'https://api.example.com/v1/chat/completions',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 14,
                  ),
                  controller:
                      TextEditingController(text: _apiEndpoint),
                  onChanged: (v) => _apiEndpoint = v,
                ),
              ],
            ),
          ),

        // Model name (for custom)
        if (isCustom)
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'モデル', // TODO: Localize
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: 4),
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'gpt-4o-mini',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 14,
                  ),
                  controller: TextEditingController(text: _apiModel),
                  onChanged: (v) => _apiModel = v,
                ),
              ],
            ),
          ),

        // Non-custom, non-localAI: show endpoint and model as read-only
        if (!isCustom && !isLocalAI) ...[
          ListTile(
            dense: true,
            title: Text(
              'エンドポイント', // TODO: Localize
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.secondary,
              ),
            ),
            trailing: Text(
              _apiEndpoint,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.secondary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ListTile(
            dense: true,
            title: Text(
              'モデル', // TODO: Localize
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.secondary,
              ),
            ),
            trailing: Text(
              _apiModel,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.secondary,
              ),
            ),
          ),
        ],

        // Save button (not needed for localAI)
        if (!isLocalAI) Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saveTranslationSettings,
              child: Text(
                _showSaved
                    ? '保存しました' // TODO: Localize
                    : '保存', // TODO: Localize
              ),
            ),
          ),
        ),

        // Footer text
        if (!isLocalAI) Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(
            'OpenAI互換APIに対応（OpenAI、OpenRouter等）。APIキーはセキュアストレージに安全に保存されます。', // TODO: Localize
            style: TextStyle(
              fontSize: 11,
              color: theme.colorScheme.secondary,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _saveTranslationSettings() async {
    final service = TranslationService.shared;
    await service.setAPIKey(_apiKey);
    service.endpoint =
        _apiEndpoint.isEmpty ? _providerEndpoint(_selectedProvider) : _apiEndpoint;
    service.model =
        _apiModel.isEmpty ? _providerDefaultModel(_selectedProvider) : _apiModel;
    await service.saveSettings();
    if (mounted) {
      setState(() => _showSaved = true);
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => _showSaved = false);
      });
    }
  }

  // ---------------------------------------------------------------------------
  // Display name helpers
  // ---------------------------------------------------------------------------

  String _providerDisplayName(APIProvider p) {
    switch (p) {
      case APIProvider.localAI:
        return 'ローカルAI（Apple）';
      case APIProvider.openrouter:
        return 'OpenRouter';
      case APIProvider.openai:
        return 'OpenAI';
      case APIProvider.custom:
        return 'Custom';
    }
  }

  String _providerEndpoint(APIProvider p) {
    switch (p) {
      case APIProvider.localAI:
        return '';
      case APIProvider.openrouter:
        return 'https://openrouter.ai/api/v1/chat/completions';
      case APIProvider.openai:
        return 'https://api.openai.com/v1/chat/completions';
      case APIProvider.custom:
        return '';
    }
  }

  String _providerDefaultModel(APIProvider p) {
    switch (p) {
      case APIProvider.localAI:
        return '';
      case APIProvider.openrouter:
        return 'openai/gpt-4o-mini';
      case APIProvider.openai:
        return 'gpt-4o-mini';
      case APIProvider.custom:
        return '';
    }
  }

  String _translationLevelDisplayName(TranslationLevel l) {
    switch (l) {
      case TranslationLevel.general:
        return '一般向け';
      case TranslationLevel.student:
        return '学生向け';
      case TranslationLevel.researcher:
        return '研究者向け';
    }
  }

  String _translationLevelDescription(TranslationLevel l) {
    switch (l) {
      case TranslationLevel.general:
        return 'シンプルな現代語訳と簡単な解説';
      case TranslationLevel.student:
        return '正確な現代語訳、語彙注釈、文脈説明';
      case TranslationLevel.researcher:
        return '逐語訳、詳細な語彙解説、分析';
    }
  }

  String _targetLanguageDisplayName(TargetLanguage l) {
    switch (l) {
      case TargetLanguage.japanese:
        return '日本語';
      case TargetLanguage.english:
        return 'English';
    }
  }

  // ---------------------------------------------------------------------------
  // License detail page
  // ---------------------------------------------------------------------------

  void _showLicenseDetail(
    BuildContext context, {
    required String title,
    required String copyright,
    required String license,
    required String url,
    required String fullText,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(copyright),
                const SizedBox(height: 4),
                Text(
                  license,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  url,
                  style: const TextStyle(
                    color: Colors.blue,
                    decoration: TextDecoration.underline,
                  ),
                ),
                const Divider(height: 24),
                Text(
                  fullText,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // License texts
  // ---------------------------------------------------------------------------

  static const String _ccby4FullText = '''
Creative Commons Attribution 4.0 International Public License

By exercising the Licensed Rights (defined below), You accept and agree to be bound by the terms and conditions of this Creative Commons Attribution 4.0 International Public License ("Public License"). To the extent this Public License may be interpreted as a contract, You are granted the Licensed Rights in consideration of Your acceptance of these terms and conditions, and the Licensor grants You such rights in consideration of benefits the Licensor receives from making the Licensed Material available under these terms and conditions.

Section 1 - Definitions.
a. Adapted Material means material subject to Copyright and Similar Rights that is derived from or based upon the Licensed Material and in which the Licensed Material is translated, altered, arranged, transformed, or otherwise modified in a manner requiring permission under the Copyright and Similar Rights held by the Licensor.
b. Copyright and Similar Rights means copyright and/or similar rights closely related to copyright.
c. Licensed Material means the artistic or literary work, database, or other material to which the Licensor applied this Public License.
d. Licensed Rights means the rights granted to You subject to the terms and conditions of this Public License.
e. Licensor means the individual(s) or entity(ies) granting rights under this Public License.
f. Share means to provide material to the public by any means or process.
g. You means the individual or entity exercising the Licensed Rights under this Public License.

Section 2 - Scope.
a. License grant. Subject to the terms and conditions of this Public License, the Licensor hereby grants You a worldwide, royalty-free, non-sublicensable, non-exclusive, irrevocable license to reproduce and Share the Licensed Material, in whole or in part; and produce, reproduce, and Share Adapted Material.
b. The Licensor shall not be bound by any additional or different terms or conditions communicated by You unless expressly agreed.

Section 3 - License Conditions.
Attribution. If You Share the Licensed Material, You must retain identification of the creator(s), a copyright notice, a notice that refers to this Public License, a notice that refers to the disclaimer of warranties, and a URI or hyperlink to the Licensed Material.

Section 4 - Disclaimer of Warranties and Limitation of Liability.
The Licensed Material is provided "as-is" and "as-available", and the Licensor makes no representations or warranties of any kind concerning the Licensed Material.

For the full license text, visit:
https://creativecommons.org/licenses/by/4.0/legalcode''';

  static const String _mitFullText = '''
MIT License

Copyright (c) Microsoft Corporation

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.''';
}

// =============================================================================
// Section header widget
// =============================================================================

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.secondary,
        ),
      ),
    );
  }
}
