class Detection {
  final List<int> box; // [x1, y1, x2, y2]
  final double score;
  final int classId;
  final String className;
  String text;
  int id;
  double predCharCount;

  Detection({
    required this.box,
    required this.score,
    required this.classId,
    required this.className,
    this.text = '',
    this.id = 0,
    this.predCharCount = 100.0,
  });

  factory Detection.fromJson(Map<String, dynamic> json) => Detection(
        box: List<int>.from(json['box']),
        score: (json['score'] as num).toDouble(),
        classId: json['classId'] as int,
        className: json['className'] as String,
        text: json['text'] as String? ?? '',
        id: json['id'] as int? ?? 0,
        predCharCount: (json['predCharCount'] as num?)?.toDouble() ?? 100.0,
      );

  Map<String, dynamic> toJson() => {
        'box': box,
        'score': score,
        'classId': classId,
        'className': className,
        'text': text,
        'id': id,
        'predCharCount': predCharCount,
      };
}
