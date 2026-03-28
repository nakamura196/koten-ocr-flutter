import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'keychain_helper.dart';

// ---------------------------------------------------------------------------
// Enums
// ---------------------------------------------------------------------------

enum APIProvider { localAI, openrouter, openai, custom }

enum TargetLanguage { japanese, english }

enum TranslationLevel { general, student, researcher }

enum TranslationError { noAPIKey, networkError, invalidResponse, serverError }

class TranslationException implements Exception {
  final TranslationError error;
  final String? message;
  TranslationException(this.error, [this.message]);

  @override
  String toString() => 'TranslationException($error${message != null ? ': $message' : ''})';
}

// ---------------------------------------------------------------------------
// System prompts
// ---------------------------------------------------------------------------

const _japanesePrompts = <TranslationLevel, String>{
  TranslationLevel.general:
      'あなたは古典日本語の専門家です。与えられた古文を現代日本語に翻訳してください。\n'
      '以下の形式で出力してください：\n\n'
      '【現代語訳】\n'
      '自然で読みやすい現代語訳を書いてください。\n\n'
      '【解説】\n'
      'この文章がどのような作品・資料のものか（わかる場合）、時代背景や内容の簡単な説明を2〜3文で書いてください。',
  TranslationLevel.student:
      'あなたは古典日本語の専門家です。与えられた古文を学習者向けに詳しく翻訳・解説してください。\n'
      '以下の形式で出力してください：\n\n'
      '【現代語訳】\n'
      '原文に忠実で正確な現代語訳を書いてください。\n\n'
      '【語注】\n'
      '重要な古語・文法事項を箇条書きで説明してください（例：「あけぼの」＝夜明け）。\n\n'
      '【解説】\n'
      '作品名（わかる場合）、時代、ジャンル、文学的特徴などを説明してください。',
  TranslationLevel.researcher:
      'あなたは古典日本語・古典文学の研究者です。与えられた古文を学術的に正確に分析してください。\n'
      '以下の形式で出力してください：\n\n'
      '【直訳】\n'
      '原文の構造に忠実な逐語的翻訳を書いてください。\n\n'
      '【語釈】\n'
      '重要な語句について、語義・用法・文法的説明を箇条書きで記してください。\n\n'
      '【解題】\n'
      '作品・資料の同定（可能な場合）、成立時期、ジャンル、書誌的情報、文学史的・歴史的位置づけについて記してください。',
};

const _englishPrompts = <TranslationLevel, String>{
  TranslationLevel.general:
      'You are an expert in classical Japanese literature. Translate the given classical Japanese (kobun/kuzushiji) text into modern English.\n'
      'Use the following format:\n\n'
      '[Translation]\n'
      'Provide a natural, readable English translation.\n\n'
      '[Commentary]\n'
      'Briefly describe what kind of text/work this is (if identifiable), its historical period, and context in 2-3 sentences.',
  TranslationLevel.student:
      'You are an expert in classical Japanese literature. Translate and annotate the given classical Japanese text for learners.\n'
      'Use the following format:\n\n'
      '[Translation]\n'
      'Provide an accurate English translation faithful to the original.\n\n'
      '[Vocabulary]\n'
      'List important classical Japanese terms with their readings and meanings (e.g., あけぼの (akebono) = dawn).\n\n'
      '[Commentary]\n'
      'Explain the work (if identifiable), its period, genre, and literary significance.',
  TranslationLevel.researcher:
      'You are a scholar of classical Japanese language and literature. Provide an academic analysis of the given classical Japanese text.\n'
      'Use the following format:\n\n'
      '[Literal Translation]\n'
      'Provide a word-by-word translation preserving the original syntactic structure.\n\n'
      '[Glossary]\n'
      'For key terms, provide: reading, meaning, grammatical analysis, and usage notes.\n\n'
      '[Bibliographic Note]\n'
      'Identify the work (if possible), its date of composition, genre, bibliographic details, and place in literary/historical context.',
};

// ---------------------------------------------------------------------------
// JSON response models
// ---------------------------------------------------------------------------

class ChatChoice {
  final ChatMessage message;
  ChatChoice({required this.message});

  factory ChatChoice.fromJson(Map<String, dynamic> json) =>
      ChatChoice(message: ChatMessage.fromJson(json['message'] as Map<String, dynamic>));
}

class ChatMessage {
  final String role;
  final String content;
  ChatMessage({required this.role, required this.content});

  factory ChatMessage.fromJson(Map<String, dynamic> json) =>
      ChatMessage(role: json['role'] as String, content: json['content'] as String);
}

class ChatResponse {
  final List<ChatChoice> choices;
  ChatResponse({required this.choices});

  factory ChatResponse.fromJson(Map<String, dynamic> json) => ChatResponse(
        choices: (json['choices'] as List)
            .map((c) => ChatChoice.fromJson(c as Map<String, dynamic>))
            .toList(),
      );
}

class APIError {
  final APIErrorBody error;
  APIError({required this.error});

  factory APIError.fromJson(Map<String, dynamic> json) =>
      APIError(error: APIErrorBody.fromJson(json['error'] as Map<String, dynamic>));
}

class APIErrorBody {
  final String message;
  final String? type;
  APIErrorBody({required this.message, this.type});

  factory APIErrorBody.fromJson(Map<String, dynamic> json) =>
      APIErrorBody(message: json['message'] as String, type: json['type'] as String?);
}

// ---------------------------------------------------------------------------
// Preferences keys
// ---------------------------------------------------------------------------

const _keyProvider = 'translation_provider';
const _keyEndpoint = 'translation_endpoint';
const _keyModel = 'translation_model';
const _keyLevel = 'translation_level';
const _keyTargetLanguage = 'translation_target_language';
const _keychainAPIKey = 'translation_api_key';

// ---------------------------------------------------------------------------
// TranslationService (singleton)
// ---------------------------------------------------------------------------

class TranslationService {
  TranslationService._();
  static final TranslationService shared = TranslationService._();

  // MethodChannel for Apple Foundation Models
  static const _localAIChannel = MethodChannel('com.nakamura196.kotenocr/local_ai');

  // Defaults
  static const defaultEndpoint = 'https://openrouter.ai/api/v1/chat/completions';
  static const defaultModel = 'openai/gpt-4o-mini';

  // Current settings (in-memory cache)
  APIProvider provider = APIProvider.openrouter;
  String endpoint = defaultEndpoint;
  String model = defaultModel;
  TranslationLevel level = TranslationLevel.general;
  TargetLanguage targetLanguage = TargetLanguage.japanese;

  // -------------------------------------------------------------------------
  // Persistence
  // -------------------------------------------------------------------------

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    // Support both name-based (new) and index-based (legacy) provider storage
    final providerName = prefs.getString('${_keyProvider}_name');
    if (providerName != null) {
      provider = APIProvider.values.firstWhere(
        (p) => p.name == providerName,
        orElse: () => APIProvider.openrouter,
      );
    } else {
      final providerIndex = prefs.getInt(_keyProvider);
      if (providerIndex != null) {
        // Legacy: indices were 0=openrouter, 1=openai, 2=custom (before localAI was added)
        const legacyMap = {0: APIProvider.openrouter, 1: APIProvider.openai, 2: APIProvider.custom};
        provider = legacyMap[providerIndex] ?? APIProvider.openrouter;
      }
    }
    endpoint = prefs.getString(_keyEndpoint) ?? defaultEndpoint;
    model = prefs.getString(_keyModel) ?? defaultModel;
    final levelIndex = prefs.getInt(_keyLevel);
    if (levelIndex != null && levelIndex < TranslationLevel.values.length) {
      level = TranslationLevel.values[levelIndex];
    }
    final langIndex = prefs.getInt(_keyTargetLanguage);
    if (langIndex != null && langIndex < TargetLanguage.values.length) {
      targetLanguage = TargetLanguage.values[langIndex];
    }
  }

  Future<void> saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${_keyProvider}_name', provider.name);
    await prefs.setString(_keyEndpoint, endpoint);
    await prefs.setString(_keyModel, model);
    await prefs.setInt(_keyLevel, level.index);
    await prefs.setInt(_keyTargetLanguage, targetLanguage.index);
  }

  // API key -----------------------------------------------------------------

  Future<String?> getAPIKey() async {
    final key = await KeychainHelper.load(key: _keychainAPIKey);
    // Debug-only: fallback to preset key for testing.
    // Tree-shaken in release builds — never included in production.
    if ((key == null || key.isEmpty) && const bool.fromEnvironment('dart.vm.product') == false) {
      const debugKey = String.fromEnvironment('OPENROUTER_API_KEY');
      if (debugKey.isNotEmpty) return debugKey;
    }
    return key;
  }

  Future<void> setAPIKey(String value) async {
    await KeychainHelper.save(key: _keychainAPIKey, value: value);
  }

  Future<void> deleteAPIKey() async {
    await KeychainHelper.delete(key: _keychainAPIKey);
  }

  // -------------------------------------------------------------------------
  // Local AI
  // -------------------------------------------------------------------------

  /// Check if Apple Foundation Models is available (iOS 26+ only).
  Future<bool> isLocalAIAvailable() async {
    if (!Platform.isIOS) return false;
    try {
      final result = await _localAIChannel.invokeMethod<bool>('isAvailable');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  // -------------------------------------------------------------------------
  // Translation
  // -------------------------------------------------------------------------

  String _systemPrompt() {
    final prompts = targetLanguage == TargetLanguage.japanese ? _japanesePrompts : _englishPrompts;
    return prompts[level]!;
  }

  String _resolvedEndpoint() {
    switch (provider) {
      case APIProvider.localAI:
        return '';
      case APIProvider.openrouter:
        return defaultEndpoint;
      case APIProvider.openai:
        return 'https://api.openai.com/v1/chat/completions';
      case APIProvider.custom:
        return endpoint;
    }
  }

  Future<String> translate(String text) async {
    if (provider == APIProvider.localAI) {
      return _translateWithLocalAI(text);
    }

    final apiKey = await getAPIKey();
    if (apiKey == null || apiKey.isEmpty) {
      throw TranslationException(TranslationError.noAPIKey);
    }

    final url = Uri.parse(_resolvedEndpoint());
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $apiKey',
    };
    // OpenRouter recommends these headers
    if (provider == APIProvider.openrouter) {
      headers['HTTP-Referer'] = 'com.nakamura196.kotenocr';
      headers['X-Title'] = 'KotenOCR';
    }

    final body = jsonEncode({
      'model': model,
      'messages': [
        {'role': 'system', 'content': _systemPrompt()},
        {'role': 'user', 'content': text},
      ],
    });

    final http.Response response;
    try {
      response = await http.post(url, headers: headers, body: body);
    } catch (e) {
      throw TranslationException(TranslationError.networkError, e.toString());
    }

    if (response.statusCode != 200) {
      try {
        final errorJson = jsonDecode(response.body) as Map<String, dynamic>;
        final apiError = APIError.fromJson(errorJson);
        throw TranslationException(
          TranslationError.serverError,
          apiError.error.message,
        );
      } catch (e) {
        if (e is TranslationException) rethrow;
        throw TranslationException(
          TranslationError.serverError,
          'HTTP ${response.statusCode}: ${response.body}',
        );
      }
    }

    try {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final chatResponse = ChatResponse.fromJson(json);
      if (chatResponse.choices.isEmpty) {
        throw TranslationException(TranslationError.invalidResponse, 'No choices in response');
      }
      return chatResponse.choices.first.message.content;
    } catch (e) {
      if (e is TranslationException) rethrow;
      throw TranslationException(TranslationError.invalidResponse, e.toString());
    }
  }

  Future<String> _translateWithLocalAI(String text) async {
    try {
      final result = await _localAIChannel.invokeMethod<String>('translate', {
        'text': text,
        'systemPrompt': _systemPrompt(),
      });
      if (result == null || result.isEmpty) {
        throw TranslationException(TranslationError.invalidResponse, 'Empty response from local AI');
      }
      return result;
    } on PlatformException catch (e) {
      throw TranslationException(
        TranslationError.serverError,
        e.message ?? 'Local AI error',
      );
    }
  }
}
