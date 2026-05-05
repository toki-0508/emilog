import 'dart:convert';

class ActivityEntry {
  ActivityEntry({
    required this.id,
    required this.tagId,
    required this.startAt,
    this.endAt,
    this.note = '',
  });

  final int id;
  final int tagId;
  final DateTime startAt;
  DateTime? endAt;
  String note;

  bool get isActive => endAt == null;

  Duration get duration {
    final endTime = endAt ?? DateTime.now();
    return endTime.difference(startAt);
  }

  factory ActivityEntry.fromJson(Map<String, dynamic> json) {
    return ActivityEntry(
      id: json['id'] as int,
      tagId: json['tagId'] as int,
      startAt: DateTime.parse(json['startAt'] as String),
      endAt: json['endAt'] == null ? null : DateTime.parse(json['endAt'] as String),
      note: json['note'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tagId': tagId,
      'startAt': startAt.toIso8601String(),
      'endAt': endAt?.toIso8601String(),
      'note': note,
    };
  }

  String toJsonString() => json.encode(toJson());
}
