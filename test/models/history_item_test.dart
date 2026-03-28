import 'package:flutter_test/flutter_test.dart';
import 'package:koten_ocr/models/detection.dart';
import 'package:koten_ocr/services/history_manager.dart';

void main() {
  group('HistoryItem', () {
    test('fromJson parses all fields', () {
      final json = {
        'id': 'abc-123',
        'date': '2025-06-15T10:30:00.000',
        'text': '古典テキスト',
        'detections': [
          {
            'box': [10, 20, 100, 200],
            'score': 0.9,
            'classId': 0,
            'className': 'text',
            'text': '漢',
          }
        ],
        'imageFileName': 'abc-123.jpg',
        'translatedText': '翻訳結果',
      };

      final item = HistoryItem.fromJson(json);
      expect(item.id, 'abc-123');
      expect(item.date, DateTime.parse('2025-06-15T10:30:00.000'));
      expect(item.text, '古典テキスト');
      expect(item.detections.length, 1);
      expect(item.detections[0].text, '漢');
      expect(item.imageFileName, 'abc-123.jpg');
      expect(item.translatedText, '翻訳結果');
    });

    test('fromJson handles null translatedText', () {
      final json = {
        'id': 'xyz',
        'date': '2025-01-01T00:00:00.000',
        'text': '',
        'detections': <Map<String, dynamic>>[],
        'imageFileName': 'xyz.jpg',
      };

      final item = HistoryItem.fromJson(json);
      expect(item.translatedText, isNull);
    });

    test('toJson serializes all fields', () {
      final item = HistoryItem(
        id: 'test-id',
        date: DateTime(2025, 3, 15, 12, 0),
        text: 'テスト',
        detections: [
          Detection(
            box: [0, 0, 50, 50],
            score: 0.8,
            classId: 0,
            className: 'text',
            text: 'あ',
          ),
        ],
        imageFileName: 'test-id.jpg',
        translatedText: '翻訳',
      );

      final json = item.toJson();
      expect(json['id'], 'test-id');
      expect(json['date'], contains('2025-03-15'));
      expect(json['text'], 'テスト');
      expect(json['detections'], isList);
      expect((json['detections'] as List).length, 1);
      expect(json['imageFileName'], 'test-id.jpg');
      expect(json['translatedText'], '翻訳');
    });

    test('round-trip fromJson/toJson preserves data', () {
      final original = HistoryItem(
        id: 'round-trip',
        date: DateTime(2025, 6, 1, 9, 30),
        text: '源氏物語',
        detections: [
          Detection(
            box: [10, 20, 30, 40],
            score: 0.95,
            classId: 0,
            className: 'text',
            text: '源',
            id: 1,
          ),
          Detection(
            box: [50, 60, 70, 80],
            score: 0.87,
            classId: 0,
            className: 'text',
            text: '氏',
            id: 2,
          ),
        ],
        imageFileName: 'round-trip.jpg',
        translatedText: 'The Tale of Genji',
      );

      final restored = HistoryItem.fromJson(original.toJson());
      expect(restored.id, original.id);
      expect(restored.date, original.date);
      expect(restored.text, original.text);
      expect(restored.detections.length, original.detections.length);
      expect(restored.detections[0].text, '源');
      expect(restored.detections[1].text, '氏');
      expect(restored.imageFileName, original.imageFileName);
      expect(restored.translatedText, original.translatedText);
    });

    test('fromJson with empty detections list', () {
      final json = {
        'id': 'empty',
        'date': '2025-01-01T00:00:00.000',
        'text': '',
        'detections': <Map<String, dynamic>>[],
        'imageFileName': 'empty.jpg',
      };

      final item = HistoryItem.fromJson(json);
      expect(item.detections, isEmpty);
    });

    test('translatedText is mutable', () {
      final item = HistoryItem(
        id: 'mut',
        date: DateTime.now(),
        text: 'text',
        detections: [],
        imageFileName: 'mut.jpg',
      );
      expect(item.translatedText, isNull);
      item.translatedText = '新しい翻訳';
      expect(item.translatedText, '新しい翻訳');
    });
  });
}
