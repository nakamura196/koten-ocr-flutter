import 'package:flutter_test/flutter_test.dart';
import 'package:koten_ocr/models/detection.dart';

void main() {
  group('Detection', () {
    test('fromJson parses all fields', () {
      final json = {
        'box': [10, 20, 100, 200],
        'score': 0.95,
        'classId': 0,
        'className': 'text',
        'text': '漢字',
        'id': 5,
      };
      final d = Detection.fromJson(json);
      expect(d.box, [10, 20, 100, 200]);
      expect(d.score, 0.95);
      expect(d.classId, 0);
      expect(d.className, 'text');
      expect(d.text, '漢字');
      expect(d.id, 5);
    });

    test('fromJson uses defaults for optional fields', () {
      final json = {
        'box': [0, 0, 50, 50],
        'score': 0.5,
        'classId': 1,
        'className': 'class_1',
      };
      final d = Detection.fromJson(json);
      expect(d.text, '');
      expect(d.id, 0);
    });

    test('fromJson handles score as int', () {
      final json = {
        'box': [0, 0, 50, 50],
        'score': 1, // int, not double
        'classId': 0,
        'className': 'text',
      };
      final d = Detection.fromJson(json);
      expect(d.score, 1.0);
    });

    test('toJson serializes all fields', () {
      final d = Detection(
        box: [10, 20, 100, 200],
        score: 0.85,
        classId: 0,
        className: 'text',
        text: 'テスト',
        id: 3,
      );
      final json = d.toJson();
      expect(json['box'], [10, 20, 100, 200]);
      expect(json['score'], 0.85);
      expect(json['classId'], 0);
      expect(json['className'], 'text');
      expect(json['text'], 'テスト');
      expect(json['id'], 3);
    });

    test('round-trip fromJson/toJson preserves data', () {
      final original = Detection(
        box: [5, 10, 150, 300],
        score: 0.72,
        classId: 0,
        className: 'text',
        text: '古典',
        id: 42,
      );
      final restored = Detection.fromJson(original.toJson());
      expect(restored.box, original.box);
      expect(restored.score, original.score);
      expect(restored.classId, original.classId);
      expect(restored.className, original.className);
      expect(restored.text, original.text);
      expect(restored.id, original.id);
    });

    test('text field is mutable', () {
      final d = Detection(
        box: [0, 0, 10, 10],
        score: 0.9,
        classId: 0,
        className: 'text',
      );
      expect(d.text, '');
      d.text = '修正後';
      expect(d.text, '修正後');
    });
  });
}
