import 'package:flutter_test/flutter_test.dart';
import 'package:koten_ocr/services/translation_service.dart';

void main() {
  group('ChatResponse.fromJson', () {
    test('parses valid response', () {
      final json = {
        'choices': [
          {
            'message': {'role': 'assistant', 'content': '翻訳結果です。'}
          }
        ]
      };
      final response = ChatResponse.fromJson(json);
      expect(response.choices.length, 1);
      expect(response.choices[0].message.role, 'assistant');
      expect(response.choices[0].message.content, '翻訳結果です。');
    });

    test('parses response with multiple choices', () {
      final json = {
        'choices': [
          {
            'message': {'role': 'assistant', 'content': 'first'}
          },
          {
            'message': {'role': 'assistant', 'content': 'second'}
          }
        ]
      };
      final response = ChatResponse.fromJson(json);
      expect(response.choices.length, 2);
      expect(response.choices[1].message.content, 'second');
    });

    test('parses response with empty choices', () {
      final json = {'choices': <Map<String, dynamic>>[]};
      final response = ChatResponse.fromJson(json);
      expect(response.choices, isEmpty);
    });
  });

  group('ChatMessage.fromJson', () {
    test('parses role and content', () {
      final json = {'role': 'user', 'content': 'テスト'};
      final msg = ChatMessage.fromJson(json);
      expect(msg.role, 'user');
      expect(msg.content, 'テスト');
    });
  });

  group('APIError.fromJson', () {
    test('parses error with type', () {
      final json = {
        'error': {
          'message': 'Invalid API key',
          'type': 'authentication_error',
        }
      };
      final err = APIError.fromJson(json);
      expect(err.error.message, 'Invalid API key');
      expect(err.error.type, 'authentication_error');
    });

    test('parses error without type', () {
      final json = {
        'error': {
          'message': 'Something went wrong',
          'type': null,
        }
      };
      final err = APIError.fromJson(json);
      expect(err.error.message, 'Something went wrong');
      expect(err.error.type, isNull);
    });
  });

  group('TranslationException', () {
    test('toString without message', () {
      final e = TranslationException(TranslationError.noAPIKey);
      expect(e.toString(), contains('noAPIKey'));
    });

    test('toString with message', () {
      final e = TranslationException(
        TranslationError.serverError,
        'rate limit exceeded',
      );
      expect(e.toString(), contains('serverError'));
      expect(e.toString(), contains('rate limit exceeded'));
    });
  });

  group('TranslationService endpoint resolution', () {
    late TranslationService service;

    setUp(() {
      service = TranslationService.shared;
    });

    test('openrouter uses default endpoint', () {
      service.provider = APIProvider.openrouter;
      // _resolvedEndpoint is private, but we can verify the constant
      expect(TranslationService.defaultEndpoint,
          'https://openrouter.ai/api/v1/chat/completions');
    });

    test('default model is set', () {
      expect(TranslationService.defaultModel, 'openai/gpt-4o-mini');
    });
  });

  group('TranslationService settings', () {
    test('all APIProvider values are defined', () {
      expect(APIProvider.values.length, 3);
      expect(APIProvider.values, contains(APIProvider.openrouter));
      expect(APIProvider.values, contains(APIProvider.openai));
      expect(APIProvider.values, contains(APIProvider.custom));
    });

    test('all TranslationLevel values are defined', () {
      expect(TranslationLevel.values.length, 3);
      expect(TranslationLevel.values, contains(TranslationLevel.general));
      expect(TranslationLevel.values, contains(TranslationLevel.student));
      expect(TranslationLevel.values, contains(TranslationLevel.researcher));
    });

    test('all TargetLanguage values are defined', () {
      expect(TargetLanguage.values.length, 2);
      expect(TargetLanguage.values, contains(TargetLanguage.japanese));
      expect(TargetLanguage.values, contains(TargetLanguage.english));
    });

    test('all TranslationError values are defined', () {
      expect(TranslationError.values.length, 4);
    });
  });
}
