import 'detection.dart';

class OCRResult {
  final List<Detection> detections;
  final String text;

  OCRResult({required this.detections, required this.text});
}
