import 'dart:ui';

class TagAchievement {
  TagAchievement({
    required this.tagId,
    required this.tagName,
    required this.color,
    required this.idealMinutes,
    required this.actualMinutes,
  });

  final int tagId;
  final String tagName;
  final Color color;
  final int idealMinutes;
  final int actualMinutes;

  int get achievedMinutes =>
      actualMinutes > idealMinutes ? idealMinutes : actualMinutes;
}

class DailyAchievementReport {
  DailyAchievementReport({
    required this.date,
    required this.idealTotalMinutes,
    required this.actualTotalMinutes,
    required this.achievedTotalMinutes,
    required this.byTag,
  });

  final DateTime date;
  final int idealTotalMinutes;
  final int actualTotalMinutes;
  final int achievedTotalMinutes;
  final List<TagAchievement> byTag;

  double get achievementRate =>
      idealTotalMinutes == 0 ? 0 : achievedTotalMinutes / idealTotalMinutes;
}
