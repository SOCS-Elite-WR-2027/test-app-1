/// A legal-awareness learning topic shown on the dashboard and learn list.
class Topic {
  const Topic({
    required this.id,
    required this.title,
    required this.category,
    required this.summary,
    this.readMinutes = 5,
    this.lessonCount = 0,
  });

  final String id;
  final String title;
  final String category;
  final String summary;
  final int readMinutes;
  final int lessonCount;

  factory Topic.fromJson(Map<String, dynamic> json) => Topic(
        id: json['id'] as String,
        title: json['title'] as String,
        category: json['category'] as String,
        summary: json['summary'] as String,
        readMinutes: json['readMinutes'] as int? ?? 5,
        lessonCount: json['lessonCount'] as int? ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'summary': summary,
        'readMinutes': readMinutes,
        'lessonCount': lessonCount,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Topic && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
