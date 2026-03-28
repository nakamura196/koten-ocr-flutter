import 'package:flutter_test/flutter_test.dart';
import 'package:koten_ocr/models/detection.dart';
import 'package:koten_ocr/ocr/reading_order.dart';

Detection _det(int x1, int y1, int x2, int y2, {String text = ''}) {
  return Detection(
    box: [x1, y1, x2, y2],
    score: 0.9,
    classId: 0,
    className: 'text',
    text: text,
  );
}

void main() {
  late ReadingOrderProcessor processor;

  setUp(() {
    processor = ReadingOrderProcessor();
  });

  group('ReadingOrderProcessor', () {
    test('empty detections returns empty', () {
      final result = processor.process([], 1000, 1000);
      expect(result, isEmpty);
    });

    test('single detection returns as-is', () {
      final det = _det(100, 100, 200, 130, text: 'A');
      final result = processor.process([det], 1000, 1000);
      expect(result.length, 1);
      expect(result[0].text, 'A');
    });

    test('horizontal text: top-to-bottom, left-to-right', () {
      // Wide boxes (width > height) → horizontal text
      final detections = [
        _det(50, 200, 400, 230, text: 'line2'), // second line
        _det(50, 100, 400, 130, text: 'line1'), // first line
        _det(50, 300, 400, 330, text: 'line3'), // third line
      ];
      final result = processor.process(detections, 500, 500);
      expect(result.map((d) => d.text).toList(), ['line1', 'line2', 'line3']);
    });

    test('vertical text: right-to-left columns', () {
      // Tall boxes (height > width) → vertical text
      final detections = [
        _det(100, 50, 130, 400, text: 'col3'), // leftmost = last
        _det(200, 50, 230, 400, text: 'col2'), // middle
        _det(300, 50, 330, 400, text: 'col1'), // rightmost = first
      ];
      final result = processor.process(detections, 500, 500);
      expect(result.map((d) => d.text).toList(), ['col1', 'col2', 'col3']);
    });

    test('preserves all detections', () {
      final detections = List.generate(
        20,
        (i) => _det(i * 10, i * 20, i * 10 + 50, i * 20 + 15, text: '$i'),
      );
      final result = processor.process(detections, 1000, 1000);
      expect(result.length, 20);
    });

    test('two separate blocks horizontal', () {
      // Top block
      final topLine1 = _det(50, 50, 400, 80, text: 'top1');
      final topLine2 = _det(50, 100, 400, 130, text: 'top2');
      // Bottom block (well separated)
      final bottomLine1 = _det(50, 400, 400, 430, text: 'bottom1');
      final bottomLine2 = _det(50, 450, 400, 480, text: 'bottom2');

      final detections = [bottomLine2, topLine1, bottomLine1, topLine2];
      final result = processor.process(detections, 500, 600);
      final texts = result.map((d) => d.text).toList();
      // Top block should come before bottom block
      expect(texts.indexOf('top1'), lessThan(texts.indexOf('bottom1')));
      expect(texts.indexOf('top2'), lessThan(texts.indexOf('bottom2')));
    });

    test('mixed: many detections do not crash', () {
      final detections = List.generate(
        100,
        (i) => _det(
          (i % 10) * 100,
          (i ~/ 10) * 50,
          (i % 10) * 100 + 80,
          (i ~/ 10) * 50 + 15,
          text: 'box$i',
        ),
      );
      // Should not throw
      final result = processor.process(detections, 1200, 600);
      expect(result.length, 100);
    });
  });
}
