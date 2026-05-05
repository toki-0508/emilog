import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/activity_entry.dart';
import '../models/daily_achievement_report.dart';
import '../models/ideal_schedule.dart';
import '../models/tag.dart';

enum ActivityMutationResult {
  success,
  notEditableDay,
  invalidRange,
  overlap,
  notFound,
}

class AppState extends ChangeNotifier {
  AppState();

  List<Tag> tags = [];
  List<ActivityEntry> activities = [];
  List<IdealSchedule> idealSchedules = [];

  SharedPreferences? _prefs;
  int _nextTagId = 1;
  int _nextActivityId = 1;
  String _profileName = 'ユーザー';

  static const String _lastAchievementReportDateKey =
      'emilog_last_achievement_report_date';
  static const String _profileNameKey = 'emilog_profile_name';

  String get profileName => _profileName;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final rawProfileName = _prefs?.getString(_profileNameKey);
    final normalizedProfileName = rawProfileName?.trim();
    if (normalizedProfileName != null && normalizedProfileName.isNotEmpty) {
      _profileName = normalizedProfileName;
    }

    final rawTags = _prefs?.getString('emilog_tags');
    final rawActivities = _prefs?.getString('emilog_activities');

    if (rawTags != null) {
      final List<dynamic> decoded = json.decode(rawTags) as List<dynamic>;
      tags = decoded
          .map((value) => Tag.fromJson(value as Map<String, dynamic>))
          .toList();
      _nextTagId = tags
              .map((tag) => tag.id)
              .fold<int>(0, (prev, id) => id > prev ? id : prev) +
          1;
    }

    if (rawActivities != null) {
      final List<dynamic> decoded = json.decode(rawActivities) as List<dynamic>;
      activities = decoded
          .map((value) => ActivityEntry.fromJson(value as Map<String, dynamic>))
          .toList();
      _nextActivityId = activities
              .map((item) => item.id)
              .fold<int>(0, (prev, id) => id > prev ? id : prev) +
          1;
    }

    final rawSchedules = _prefs?.getString('emilog_ideal_schedules');
    if (rawSchedules != null) {
      final List<dynamic> decoded = json.decode(rawSchedules) as List<dynamic>;
      idealSchedules = decoded
          .map((value) => IdealSchedule.fromJson(value as Map<String, dynamic>))
          .toList();
    }

    if (tags.isEmpty) {
      tags = [
        Tag(
            id: _nextTagId++,
            name: '勉強',
            direction: TagDirection.increase,
            colorValue: 0xFF4F46E5),
        Tag(
            id: _nextTagId++,
            name: '睡眠',
            direction: TagDirection.stabilize,
            colorValue: 0xFF0F766E),
        Tag(
            id: _nextTagId++,
            name: 'SNS',
            direction: TagDirection.decrease,
            colorValue: 0xFFB91C1C),
      ];
      save();
    }

    final rolledOver = _rolloverActiveEntryIfNeededInternal(DateTime.now());
    if (rolledOver) {
      await save();
    }

    notifyListeners();
  }

  Future<void> save() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await prefs.setString(_profileNameKey, _profileName);
    await prefs.setString(
        'emilog_tags', json.encode(tags.map((tag) => tag.toJson()).toList()));
    await prefs.setString('emilog_activities',
        json.encode(activities.map((item) => item.toJson()).toList()));
    await prefs.setString(
        'emilog_ideal_schedules',
        json.encode(
            idealSchedules.map((schedule) => schedule.toJson()).toList()));
  }

  Future<void> updateProfileName(String name) async {
    final normalized = name.trim().isEmpty ? 'ユーザー' : name.trim();
    if (_profileName == normalized) return;
    _profileName = normalized;
    await save();
    notifyListeners();
  }

  Tag _defaultTag() {
    return tags.isNotEmpty
        ? tags.first
        : Tag(
            id: _nextTagId++,
            name: '作業',
            direction: TagDirection.increase,
            colorValue: 0xFF2563EB);
  }

  Future<void> addTag(Tag tag) async {
    final newTag = Tag(
      id: _nextTagId++,
      name: tag.name,
      direction: tag.direction,
      colorValue: tag.colorValue,
      isFavorite: tag.isFavorite,
    );
    tags.add(newTag);
    await save();
    notifyListeners();
  }

  void updateTag(Tag updated) {
    final index = tags.indexWhere((tag) => tag.id == updated.id);
    if (index == -1) return;
    tags[index] = updated;
    save();
    notifyListeners();
  }

  void deleteTag(int id) {
    tags.removeWhere((tag) => tag.id == id);
    activities.removeWhere((entry) => entry.tagId == id);
    idealSchedules.removeWhere((schedule) => schedule.tagId == id);
    save();
    notifyListeners();
  }

  void addIdealSchedule(IdealSchedule schedule) {
    idealSchedules.add(schedule);
    save();
    notifyListeners();
  }

  void removeIdealSchedule(int dayOfWeek, int tagId) {
    idealSchedules.removeWhere((schedule) =>
        schedule.dayOfWeek == dayOfWeek && schedule.tagId == tagId);
    save();
    notifyListeners();
  }

  void removeIdealScheduleEntry(IdealSchedule schedule) {
    final index = idealSchedules.indexWhere((item) =>
        item.dayOfWeek == schedule.dayOfWeek &&
        item.tagId == schedule.tagId &&
        item.startHour == schedule.startHour &&
        item.startMinute == schedule.startMinute &&
        item.durationMinutes == schedule.durationMinutes);
    if (index == -1) return;
    idealSchedules.removeAt(index);
    save();
    notifyListeners();
  }

  List<IdealSchedule> getIdealSchedulesForDay(int dayOfWeek) {
    return idealSchedules
        .where((schedule) => schedule.dayOfWeek == dayOfWeek)
        .toList();
  }

  Tag? get activeTag {
    final active = activeEntry;
    if (active == null) return null;
    return tags.firstWhere((tag) => tag.id == active.tagId,
        orElse: () => _defaultTag());
  }

  ActivityEntry? get activeEntry {
    try {
      return activities.firstWhere((entry) => entry.isActive);
    } catch (_) {
      return null;
    }
  }

  List<ActivityEntry> activitiesForDate(DateTime date) {
    final target = DateTime(date.year, date.month, date.day);
    return activities.where((entry) {
      final start =
          DateTime(entry.startAt.year, entry.startAt.month, entry.startAt.day);
      return start == target;
    }).toList()
      ..sort((a, b) => a.startAt.compareTo(b.startAt));
  }

  List<ActivityEntry> get todayActivities => activitiesForDate(DateTime.now());

  void startActivity(Tag tag) {
    final now = DateTime.now();
    _rolloverActiveEntryIfNeededInternal(now);
    final current = activeEntry;
    if (current != null) {
      if (current.tagId == tag.id) {
        stopActivityAt(now);
      } else {
        stopActivityAt(now);
      }
    }

    final entry = ActivityEntry(
      id: _nextActivityId++,
      tagId: tag.id,
      startAt: now,
    );
    activities.add(entry);
    save();
    notifyListeners();
  }

  void stopActivity() {
    stopActivityAt(DateTime.now());
  }

  void stopActivityAt(DateTime at) {
    _rolloverActiveEntryIfNeededInternal(at);
    final current = activeEntry;
    if (current == null) {
      return;
    }
    if (at.isBefore(current.startAt)) {
      current.endAt = current.startAt.add(const Duration(minutes: 1));
    } else {
      current.endAt = at;
    }
    save();
    notifyListeners();
  }

  void updateActivityNote(int activityId, String note) {
    final index = activities.indexWhere((entry) => entry.id == activityId);
    if (index == -1) return;
    activities[index].note = note;
    save();
    notifyListeners();
  }

  bool updateActivityTagIfStartedToday(int activityId, int newTagId) {
    final index = activities.indexWhere((entry) => entry.id == activityId);
    if (index == -1) return false;

    final entry = activities[index];
    final now = DateTime.now();
    if (!_isSameDay(entry.startAt, now)) {
      return false;
    }

    if (entry.tagId == newTagId) return true;
    activities[index] = ActivityEntry(
      id: entry.id,
      tagId: newTagId,
      startAt: entry.startAt,
      endAt: entry.endAt,
      note: entry.note,
    );
    save();
    notifyListeners();
    return true;
  }

  ActivityMutationResult updateActivityIfStartedToday(
    int activityId, {
    required int newTagId,
    required DateTime newStartAt,
    DateTime? newEndAt,
  }) {
    final index = activities.indexWhere((entry) => entry.id == activityId);
    if (index == -1) return ActivityMutationResult.notFound;

    final entry = activities[index];
    final now = DateTime.now();
    if (!_isSameDay(entry.startAt, now)) {
      return ActivityMutationResult.notEditableDay;
    }

    if (!_isSameDay(newStartAt, entry.startAt)) {
      return ActivityMutationResult.notEditableDay;
    }

    DateTime? normalizedEnd = newEndAt;
    if (normalizedEnd != null) {
      if (!_isSameDay(normalizedEnd, entry.startAt)) {
        return ActivityMutationResult.notEditableDay;
      }
      if (!normalizedEnd.isAfter(newStartAt)) {
        normalizedEnd = newStartAt.add(const Duration(minutes: 1));
      }
      if (_hasOverlap(
        startAt: newStartAt,
        endAt: normalizedEnd,
        excludedActivityId: activityId,
      )) {
        return ActivityMutationResult.overlap;
      }
    } else {
      final dayEnd = DateTime(
        newStartAt.year,
        newStartAt.month,
        newStartAt.day,
      ).add(const Duration(days: 1));
      if (_hasOverlap(
        startAt: newStartAt,
        endAt: dayEnd,
        excludedActivityId: activityId,
      )) {
        return ActivityMutationResult.overlap;
      }
    }

    activities[index] = ActivityEntry(
      id: entry.id,
      tagId: newTagId,
      startAt: newStartAt,
      endAt: normalizedEnd,
      note: entry.note,
    );
    save();
    notifyListeners();
    return ActivityMutationResult.success;
  }

  ActivityMutationResult addActivityIfStartedToday({
    required int tagId,
    required DateTime startAt,
    required DateTime endAt,
    String note = '',
  }) {
    final now = DateTime.now();
    if (!_isSameDay(startAt, now) || !_isSameDay(endAt, now)) {
      return ActivityMutationResult.notEditableDay;
    }
    if (!endAt.isAfter(startAt)) {
      return ActivityMutationResult.invalidRange;
    }
    if (_hasOverlap(startAt: startAt, endAt: endAt)) {
      return ActivityMutationResult.overlap;
    }

    activities.add(
      ActivityEntry(
        id: _nextActivityId++,
        tagId: tagId,
        startAt: startAt,
        endAt: endAt,
        note: note,
      ),
    );
    save();
    notifyListeners();
    return ActivityMutationResult.success;
  }

  Future<void> rolloverActiveEntryIfNeeded() async {
    if (_rolloverActiveEntryIfNeededInternal(DateTime.now())) {
      await save();
      notifyListeners();
    }
  }

  bool _rolloverActiveEntryIfNeededInternal(DateTime now) {
    final current = activeEntry;
    if (current == null) return false;

    final todayStart = DateTime(now.year, now.month, now.day);
    if (!current.startAt.isBefore(todayStart)) {
      return false;
    }

    final tagId = current.tagId;
    final note = current.note;

    final firstBoundary = DateTime(
      current.startAt.year,
      current.startAt.month,
      current.startAt.day,
    ).add(const Duration(days: 1));
    current.endAt = firstBoundary;

    DateTime segmentStart = firstBoundary;
    while (segmentStart.isBefore(todayStart)) {
      final segmentEnd = DateTime(
        segmentStart.year,
        segmentStart.month,
        segmentStart.day,
      ).add(const Duration(days: 1));
      activities.add(
        ActivityEntry(
          id: _nextActivityId++,
          tagId: tagId,
          startAt: segmentStart,
          endAt: segmentEnd,
          note: note,
        ),
      );
      segmentStart = segmentEnd;
    }

    activities.add(
      ActivityEntry(
        id: _nextActivityId++,
        tagId: tagId,
        startAt: todayStart,
        note: note,
      ),
    );
    return true;
  }

  ActivityMutationResult deleteActivityIfStartedToday(int activityId) {
    final index = activities.indexWhere((entry) => entry.id == activityId);
    if (index == -1) return ActivityMutationResult.notFound;

    final entry = activities[index];
    final now = DateTime.now();
    if (!_isSameDay(entry.startAt, now)) {
      return ActivityMutationResult.notEditableDay;
    }

    activities.removeAt(index);
    save();
    notifyListeners();
    return ActivityMutationResult.success;
  }

  bool _hasOverlap({
    required DateTime startAt,
    required DateTime endAt,
    int? excludedActivityId,
  }) {
    for (final entry in activities) {
      if (excludedActivityId != null && entry.id == excludedActivityId) {
        continue;
      }

      final existingStart = entry.startAt;
      final existingEnd = entry.endAt ??
          DateTime(
            existingStart.year,
            existingStart.month,
            existingStart.day,
          ).add(const Duration(days: 1));

      final overlaps =
          startAt.isBefore(existingEnd) && endAt.isAfter(existingStart);
      if (overlaps) {
        return true;
      }
    }
    return false;
  }

  int totalMinutesForDate(DateTime date) {
    return activitiesForDate(date)
        .where((entry) => entry.endAt != null)
        .map((entry) => entry.duration.inMinutes)
        .fold(0, (sum, minutes) => sum + minutes);
  }

  String feedbackForToday() {
    final today = DateTime.now();
    final todayMinutes = totalMinutesForDate(today);
    final yesterdayMinutes =
        totalMinutesForDate(today.subtract(const Duration(days: 1)));
    if (todayMinutes == 0) {
      return '今日の最初の記録を始めましょう。短い時間からで大丈夫です。';
    }

    if (yesterdayMinutes == 0) {
      return '昨日より積極的に記録できています。今日のペースを続けてみましょう。';
    }

    final diff = todayMinutes - yesterdayMinutes;
    if (diff >= 15) {
      return '昨日より$diff分多く記録できました。いい流れです。';
    }
    if (diff <= -15) {
      return '昨日よりやや少なめです。今日はあと1つだけ記録してみるのもよいですね。';
    }
    return '昨日とほぼ同じくらいです。無理なくゆっくり続けましょう。';
  }

  List<DateTime> recentDays(int count) {
    final today = DateTime.now();
    return List.generate(
        count, (index) => today.subtract(Duration(days: index)));
  }

  String formatDate(DateTime date) {
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }

  DailyAchievementReport? pendingYesterdayAchievementReport() {
    final prefs = _prefs;
    if (prefs == null) return null;

    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day)
        .subtract(const Duration(days: 1));
    final key = _dateKey(yesterday);
    final lastShown = prefs.getString(_lastAchievementReportDateKey);
    if (lastShown == key) return null;

    final report = _buildAchievementReportForDate(yesterday);
    if (report == null) return null;

    // 理想がない日は%が出せないので表示しない
    if (report.idealTotalMinutes == 0) return null;

    return report;
  }

  Future<void> markAchievementReportShown(DateTime date) async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await prefs.setString(_lastAchievementReportDateKey, _dateKey(date));
  }

  DailyAchievementReport? _buildAchievementReportForDate(DateTime date) {
    final dayStart = DateTime(date.year, date.month, date.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    final idealSchedulesForDay = getIdealSchedulesForDay(date.weekday);
    final idealByTagId = <int, int>{};
    for (final schedule in idealSchedulesForDay) {
      idealByTagId[schedule.tagId] =
          (idealByTagId[schedule.tagId] ?? 0) + schedule.durationMinutes;
    }

    final actualByTagId = <int, int>{};
    for (final entry in activitiesForDate(date)) {
      final rawEnd = entry.endAt ?? dayEnd;
      final start = entry.startAt.isBefore(dayStart) ? dayStart : entry.startAt;
      final end = rawEnd.isAfter(dayEnd) ? dayEnd : rawEnd;
      if (!end.isAfter(start)) continue;
      final minutes = end.difference(start).inMinutes;
      if (minutes <= 0) continue;
      actualByTagId[entry.tagId] = (actualByTagId[entry.tagId] ?? 0) + minutes;
    }

    final tagById = <int, Tag>{for (final tag in tags) tag.id: tag};
    final tagIds = <int>{...idealByTagId.keys, ...actualByTagId.keys}.toList();
    if (tagIds.isEmpty) return null;

    final byTag = tagIds.map((tagId) {
      final tag = tagById[tagId] ??
          Tag(
            id: 0,
            name: '未定',
            direction: TagDirection.stabilize,
            colorValue: 0xFF666666,
          );
      return TagAchievement(
        tagId: tagId,
        tagName: tag.name,
        color: Color(tag.colorValue),
        idealMinutes: idealByTagId[tagId] ?? 0,
        actualMinutes: actualByTagId[tagId] ?? 0,
      );
    }).toList()
      ..sort((a, b) => b.idealMinutes.compareTo(a.idealMinutes));

    final idealTotalMinutes = idealByTagId.values.fold<int>(0, (s, v) => s + v);
    final actualTotalMinutes =
        actualByTagId.values.fold<int>(0, (s, v) => s + v);
    final achievedTotalMinutes =
        byTag.fold<int>(0, (s, v) => s + v.achievedMinutes);

    return DailyAchievementReport(
      date: date,
      idealTotalMinutes: idealTotalMinutes,
      actualTotalMinutes: actualTotalMinutes,
      achievedTotalMinutes: achievedTotalMinutes,
      byTag: byTag,
    );
  }

  String _dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}
