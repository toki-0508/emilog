import 'dart:convert';

class IdealSchedule {
  IdealSchedule({
    required this.dayOfWeek,
    required this.tagId,
    required this.startHour,
    required this.startMinute,
    required this.durationMinutes,
  });

  final int dayOfWeek; // 1-7 (Monday-Sunday)
  final int tagId;
  final int startHour;
  final int startMinute;
  final int durationMinutes;

  factory IdealSchedule.fromJson(Map<String, dynamic> json) {
    return IdealSchedule(
      dayOfWeek: json['dayOfWeek'] as int,
      tagId: json['tagId'] as int,
      startHour: json['startHour'] as int,
      startMinute: json['startMinute'] as int,
      durationMinutes: json['durationMinutes'] as int,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'dayOfWeek': dayOfWeek,
      'tagId': tagId,
      'startHour': startHour,
      'startMinute': startMinute,
      'durationMinutes': durationMinutes,
    };
  }

  String toJsonString() => json.encode(toJson());
}
