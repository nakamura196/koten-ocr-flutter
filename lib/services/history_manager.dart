import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../models/detection.dart';

class HistoryItem {
  final String id;
  final DateTime date;
  final String text;
  final List<Detection> detections;
  final String imageFileName;
  String? translatedText;

  HistoryItem({
    required this.id,
    required this.date,
    required this.text,
    required this.detections,
    required this.imageFileName,
    this.translatedText,
  });

  factory HistoryItem.fromJson(Map<String, dynamic> json) => HistoryItem(
        id: json['id'] as String,
        date: DateTime.parse(json['date'] as String),
        text: json['text'] as String,
        detections: (json['detections'] as List)
            .map((d) => Detection.fromJson(d as Map<String, dynamic>))
            .toList(),
        imageFileName: json['imageFileName'] as String,
        translatedText: json['translatedText'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'text': text,
        'detections': detections.map((d) => d.toJson()).toList(),
        'imageFileName': imageFileName,
        'translatedText': translatedText,
      };
}

class HistoryManager {
  static final HistoryManager shared = HistoryManager._();
  HistoryManager._();

  List<HistoryItem> items = [];

  Future<Directory> get _historyDir async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/ScanHistory');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<HistoryItem> save({
    required List<int> imageBytes,
    required List<Detection> detections,
    required String text,
  }) async {
    final id = const Uuid().v4();
    final imageFileName = '$id.jpg';
    final dir = await _historyDir;

    // Save image
    await File('${dir.path}/$imageFileName').writeAsBytes(imageBytes);

    // Save JSON
    final item = HistoryItem(
      id: id,
      date: DateTime.now(),
      text: text,
      detections: detections,
      imageFileName: imageFileName,
    );
    await File('${dir.path}/$id.json')
        .writeAsString(jsonEncode(item.toJson()));

    items.insert(0, item);
    return item;
  }

  Future<void> loadItems() async {
    final dir = await _historyDir;
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();
    items = [];
    for (final file in files) {
      try {
        final json = jsonDecode(await file.readAsString());
        items.add(HistoryItem.fromJson(json));
      } catch (_) {}
    }
    items.sort((a, b) => b.date.compareTo(a.date));
  }

  Future<void> deleteItem(HistoryItem item) async {
    final dir = await _historyDir;
    final jsonFile = File('${dir.path}/${item.id}.json');
    final imageFile = File('${dir.path}/${item.imageFileName}');
    if (await jsonFile.exists()) await jsonFile.delete();
    if (await imageFile.exists()) await imageFile.delete();
    items.removeWhere((i) => i.id == item.id);
  }

  Future<void> updateTranslation(String itemId, String translatedText) async {
    final index = items.indexWhere((i) => i.id == itemId);
    if (index < 0) return;
    items[index].translatedText = translatedText;
    final dir = await _historyDir;
    await File('${dir.path}/$itemId.json')
        .writeAsString(jsonEncode(items[index].toJson()));
  }

  Future<void> deleteAll() async {
    final dir = await _historyDir;
    for (final item in items) {
      try {
        await File('${dir.path}/${item.id}.json').delete();
      } catch (_) {}
      try {
        await File('${dir.path}/${item.imageFileName}').delete();
      } catch (_) {}
    }
    items.clear();
  }

  Future<String> imagePath(HistoryItem item) async {
    final dir = await _historyDir;
    return '${dir.path}/${item.imageFileName}';
  }
}
