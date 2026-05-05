import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/activity_entry.dart';
import '../models/ideal_schedule.dart';
import '../models/tag.dart';
import '../state/app_state.dart';
import '../widgets/activity_note_editor.dart';

class _TodayEntryEditResult {
  const _TodayEntryEditResult({
    required this.tagId,
    required this.startAt,
    required this.endAt,
    this.delete = false,
  });

  final int tagId;
  final DateTime startAt;
  final DateTime? endAt;
  final bool delete;
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool _isNowWithinIdealSchedule(DateTime now, IdealSchedule schedule) {
    const minutesPerDay = 24 * 60;
    final nowMinutes = now.hour * 60 + now.minute;
    final startMinutes = schedule.startHour * 60 + schedule.startMinute;
    final endMinutes = startMinutes + schedule.durationMinutes;
    if (endMinutes <= minutesPerDay) {
      return nowMinutes >= startMinutes && nowMinutes < endMinutes;
    }
    final wrappedEnd = endMinutes - minutesPerDay;
    return nowMinutes >= startMinutes || nowMinutes < wrappedEnd;
  }

  String _formatHm(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  void _showMutationError(
    BuildContext context,
    ActivityMutationResult result,
  ) {
    String message;
    switch (result) {
      case ActivityMutationResult.overlap:
        message = '時間が重なっているため保存できません';
        break;
      case ActivityMutationResult.notEditableDay:
        message = '記録の編集・追加は当日分のみ可能です';
        break;
      case ActivityMutationResult.invalidRange:
        message = '時刻の指定が正しくありません';
        break;
      case ActivityMutationResult.success:
        return;
      case ActivityMutationResult.notFound:
        message = '対象の記録が見つかりません';
        break;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _showTodayEntryEditDialog(
    BuildContext context, {
    required ActivityEntry entry,
    required List<Tag> tags,
  }) async {
    final state = context.read<AppState>();
    final entryDay = DateTime(
      entry.startAt.year,
      entry.startAt.month,
      entry.startAt.day,
    );
    int selectedTagId = entry.tagId;
    DateTime selectedStart = DateTime(
      entryDay.year,
      entryDay.month,
      entryDay.day,
      entry.startAt.hour,
      entry.startAt.minute,
    );
    DateTime? selectedEnd = entry.endAt == null
        ? null
        : DateTime(
            entryDay.year,
            entryDay.month,
            entryDay.day,
            entry.endAt!.hour,
            entry.endAt!.minute,
          );
    String? errorText;

    final updated = await showDialog<_TodayEntryEditResult>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> selectStartTime() async {
            final picked = await showTimePicker(
              context: dialogContext,
              initialTime: TimeOfDay.fromDateTime(selectedStart),
            );
            if (picked == null) return;
            setDialogState(() {
              selectedStart = DateTime(
                entryDay.year,
                entryDay.month,
                entryDay.day,
                picked.hour,
                picked.minute,
              );
              if (selectedEnd != null && !selectedEnd!.isAfter(selectedStart)) {
                selectedEnd = selectedStart.add(const Duration(minutes: 1));
              }
              errorText = null;
            });
          }

          Future<void> selectEndTime() async {
            if (selectedEnd == null) return;
            final picked = await showTimePicker(
              context: dialogContext,
              initialTime: TimeOfDay.fromDateTime(selectedEnd!),
            );
            if (picked == null) return;
            setDialogState(() {
              selectedEnd = DateTime(
                entryDay.year,
                entryDay.month,
                entryDay.day,
                picked.hour,
                picked.minute,
              );
              if (!selectedEnd!.isAfter(selectedStart)) {
                selectedEnd = selectedStart.add(const Duration(minutes: 1));
              }
              errorText = null;
            });
          }

          return AlertDialog(
            title: const Text('記録を編集'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  value: selectedTagId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'タグ',
                    border: OutlineInputBorder(),
                  ),
                  items: tags
                      .map(
                        (tag) => DropdownMenuItem<int>(
                          value: tag.id,
                          child: Text(tag.name),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setDialogState(() {
                      selectedTagId = value;
                    });
                  },
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('開始時刻'),
                  subtitle: Text(_formatHm(selectedStart)),
                  trailing: const Icon(Icons.schedule),
                  onTap: selectStartTime,
                ),
                if (selectedEnd != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('終了時刻'),
                    subtitle: Text(_formatHm(selectedEnd!)),
                    trailing: const Icon(Icons.schedule),
                    onTap: selectEndTime,
                  )
                else
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('終了時刻'),
                    subtitle: Text('進行中のため未設定'),
                  ),
                if (errorText != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      errorText!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(
                  _TodayEntryEditResult(
                    tagId: selectedTagId,
                    startAt: selectedStart,
                    endAt: selectedEnd,
                    delete: true,
                  ),
                ),
                child: const Text(
                  '削除',
                  style: TextStyle(color: Colors.red),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('キャンセル'),
              ),
              FilledButton(
                onPressed: () {
                  if (selectedEnd != null &&
                      !selectedEnd!.isAfter(selectedStart)) {
                    setDialogState(() {
                      errorText = '終了時刻は開始時刻より後にしてください';
                    });
                    return;
                  }
                  Navigator.of(dialogContext).pop(
                    _TodayEntryEditResult(
                      tagId: selectedTagId,
                      startAt: selectedStart,
                      endAt: selectedEnd,
                    ),
                  );
                },
                child: const Text('保存'),
              ),
            ],
          );
        },
      ),
    );

    if (updated == null) return;
    if (updated.delete) {
      final deleteResult = state.deleteActivityIfStartedToday(entry.id);
      if (deleteResult != ActivityMutationResult.success && context.mounted) {
        _showMutationError(context, deleteResult);
      }
      return;
    }

    final result = state.updateActivityIfStartedToday(
      entry.id,
      newTagId: updated.tagId,
      newStartAt: updated.startAt,
      newEndAt: updated.endAt,
    );
    if (result != ActivityMutationResult.success && context.mounted) {
      _showMutationError(context, result);
    }
  }

  Future<void> _showTodayEntryAddDialog(
    BuildContext context, {
    required List<Tag> tags,
  }) async {
    if (tags.isEmpty) return;
    final state = context.read<AppState>();
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final lastMinute = day.add(const Duration(hours: 23, minutes: 59));

    DateTime selectedStart = DateTime(
      day.year,
      day.month,
      day.day,
      now.hour,
      now.minute,
    );
    if (!selectedStart.isBefore(lastMinute)) {
      selectedStart = lastMinute.subtract(const Duration(minutes: 1));
    }
    DateTime selectedEnd = selectedStart.add(const Duration(minutes: 30));
    if (!selectedEnd.isBefore(day.add(const Duration(days: 1)))) {
      selectedEnd = lastMinute;
    }
    if (!selectedEnd.isAfter(selectedStart)) {
      selectedEnd = selectedStart.add(const Duration(minutes: 1));
    }

    int selectedTagId = tags.first.id;
    String? errorText;

    final added = await showDialog<_TodayEntryEditResult>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> selectStartTime() async {
            final picked = await showTimePicker(
              context: dialogContext,
              initialTime: TimeOfDay.fromDateTime(selectedStart),
            );
            if (picked == null) return;
            setDialogState(() {
              selectedStart = DateTime(
                day.year,
                day.month,
                day.day,
                picked.hour,
                picked.minute,
              );
              if (!selectedEnd.isAfter(selectedStart)) {
                selectedEnd = selectedStart.add(const Duration(minutes: 1));
                if (!selectedEnd.isBefore(day.add(const Duration(days: 1)))) {
                  selectedEnd = lastMinute;
                }
              }
              errorText = null;
            });
          }

          Future<void> selectEndTime() async {
            final picked = await showTimePicker(
              context: dialogContext,
              initialTime: TimeOfDay.fromDateTime(selectedEnd),
            );
            if (picked == null) return;
            setDialogState(() {
              selectedEnd = DateTime(
                day.year,
                day.month,
                day.day,
                picked.hour,
                picked.minute,
              );
              errorText = null;
            });
          }

          return AlertDialog(
            title: const Text('記録を追加'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  value: selectedTagId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'タグ',
                    border: OutlineInputBorder(),
                  ),
                  items: tags
                      .map(
                        (tag) => DropdownMenuItem<int>(
                          value: tag.id,
                          child: Text(tag.name),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setDialogState(() {
                      selectedTagId = value;
                    });
                  },
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('開始時刻'),
                  subtitle: Text(_formatHm(selectedStart)),
                  trailing: const Icon(Icons.schedule),
                  onTap: selectStartTime,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('終了時刻'),
                  subtitle: Text(_formatHm(selectedEnd)),
                  trailing: const Icon(Icons.schedule),
                  onTap: selectEndTime,
                ),
                if (errorText != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      errorText!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('キャンセル'),
              ),
              FilledButton(
                onPressed: () {
                  if (!selectedEnd.isAfter(selectedStart)) {
                    setDialogState(() {
                      errorText = '終了時刻は開始時刻より後にしてください';
                    });
                    return;
                  }
                  Navigator.of(dialogContext).pop(
                    _TodayEntryEditResult(
                      tagId: selectedTagId,
                      startAt: selectedStart,
                      endAt: selectedEnd,
                    ),
                  );
                },
                child: const Text('追加'),
              ),
            ],
          );
        },
      ),
    );

    if (added == null || added.endAt == null) return;
    final result = state.addActivityIfStartedToday(
      tagId: added.tagId,
      startAt: added.startAt,
      endAt: added.endAt!,
    );
    if (result != ActivityMutationResult.success && context.mounted) {
      _showMutationError(context, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final activeTag = state.activeTag;
    final todayEntries = state.todayActivities;
    final now = DateTime.now();
    final todayWeekday = now.weekday; // 1 = Monday, 7 = Sunday
    final idealSchedules = state.getIdealSchedulesForDay(todayWeekday);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ホーム'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (activeTag != null)
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('\u73fe在の記録',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: Color(activeTag.colorValue),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(activeTag.name,
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FilledButton.tonal(
                        onPressed: state.stopActivity,
                        child: const Text('記録を停止する'),
                      ),
                    ],
                  ),
                ),
              )
            else
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('いま何をしていますか？',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      const Text('タグを選んで記録を始めましょう。'),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text('クイックタグ',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: state.tags.map((tag) {
                return ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(tag.colorValue),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                  ),
                  onPressed: () => state.startActivity(tag),
                  child: Text(tag.name),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            if (idealSchedules.isNotEmpty) ...[
              Text('今日の理想スケジュール',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              SizedBox(
                height: 100,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: idealSchedules.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final schedule = idealSchedules[index];
                    final isCurrent = _isNowWithinIdealSchedule(now, schedule);
                    final tag = state.tags.firstWhere(
                      (tag) => tag.id == schedule.tagId,
                      orElse: () => Tag(
                          id: 0,
                          name: '未定',
                          direction: TagDirection.stabilize,
                          colorValue: 0xFF666666),
                    );
                    return Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: isCurrent ? Colors.blue : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Container(
                        width: 120,
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(tag.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                )),
                            Text(
                                '${schedule.startHour.toString().padLeft(2, '0')}:${schedule.startMinute.toString().padLeft(2, '0')}'),
                            Text('${schedule.durationMinutes}分'),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
            ],
            const Text('今日の活動',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            SizedBox(
              height: 420,
              child: DailyActivityPieChart(
                  activities: todayEntries, tags: state.tags),
            ),
            const SizedBox(height: 12),
            Text(state.feedbackForToday()),
            const SizedBox(height: 16),
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text(
                          '今日の記録',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: '記録を追加',
                          onPressed: () => _showTodayEntryAddDialog(
                            context,
                            tags: state.tags,
                          ),
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    if (todayEntries.isEmpty) ...[
                      const SizedBox(height: 8),
                      const Center(child: Text('今日の記録はまだありません。')),
                    ] else ...[
                      SizedBox(
                        height: 200,
                        child: ListView.separated(
                          itemCount: todayEntries.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 20),
                          itemBuilder: (context, index) {
                            final entry = todayEntries[index];
                            final tag = state.tags.firstWhere(
                              (tag) => tag.id == entry.tagId,
                              orElse: () => Tag(
                                  id: 0,
                                  name: '未定',
                                  direction: TagDirection.stabilize,
                                  colorValue: 0xFF666666),
                            );
                            final endTime = entry.endAt?.toLocal();
                            final isActive = entry.isActive;
                            final canEditToday =
                                _isSameDay(entry.startAt, DateTime.now());
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isActive
                                    ? Color(tag.colorValue).withAlpha(26)
                                    : null,
                                border: isActive
                                    ? Border.all(
                                        color: Color(tag.colorValue), width: 2)
                                    : null,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          color: Color(tag.colorValue),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(tag.name,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold)),
                                      if (isActive) ...[
                                        const SizedBox(width: 8),
                                        const Icon(Icons.play_arrow,
                                            size: 16, color: Colors.green),
                                        const Text('進行中',
                                            style:
                                                TextStyle(color: Colors.green)),
                                      ],
                                      const Spacer(),
                                      if (canEditToday)
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          tooltip: '記録を編集',
                                          onPressed: () =>
                                              _showTodayEntryEditDialog(
                                            context,
                                            entry: entry,
                                            tags: state.tags,
                                          ),
                                          icon:
                                              const Icon(Icons.edit, size: 18),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${entry.startAt.hour.toString().padLeft(2, '0')}:${entry.startAt.minute.toString().padLeft(2, '0')} - ${endTime != null ? '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}' : '現在'}',
                                  ),
                                  const SizedBox(height: 4),
                                  Text('所要時間 ${entry.duration.inMinutes}分'),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        height: 2,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '現在時刻: ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}',
                        style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.primary),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DailyActivityPieChart extends StatelessWidget {
  const DailyActivityPieChart(
      {super.key, required this.activities, required this.tags});

  final List<ActivityEntry> activities;
  final List<Tag> tags;
  static const int _minutesPerDay = 24 * 60;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          onTapUp: (details) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            final center = Offset(size.width / 2, size.height / 2);
            final radius = min(size.width, size.height) * 0.48;
            final touchPoint = details.localPosition;
            final dx = touchPoint.dx - center.dx;
            final dy = touchPoint.dy - center.dy;
            final distance = sqrt(dx * dx + dy * dy);
            if (distance <= radius) {
              final angle = atan2(dy, dx) + pi / 2;
              final normalizedAngle =
                  angle < 0 ? angle + 2 * pi : angle % (2 * pi);
              final minuteOfDay =
                  ((normalizedAngle / (2 * pi)) * _minutesPerDay)
                      .floor()
                      .clamp(0, _minutesPerDay - 1);
              final entry = _entryForMinute(minuteOfDay);
              if (entry == null) {
                _showTodayTagOverview(context);
              } else {
                final tag = tags.firstWhere(
                  (item) => item.id == entry.tagId,
                  orElse: () => Tag(
                    id: 0,
                    name: '未定',
                    direction: TagDirection.stabilize,
                    colorValue: 0xFF666666,
                  ),
                );
                _showTagDetails(context, tag);
              }
            }
          },
          child: CustomPaint(
            size: Size(constraints.maxWidth, constraints.maxHeight),
            painter:
                DailyActivityPiePainter(activities: activities, tags: tags),
          ),
        );
      },
    );
  }

  ActivityEntry? _entryForMinute(int minuteOfDay) {
    final sorted = activities.toList()
      ..sort((a, b) => a.startAt.compareTo(b.startAt));
    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day);
    final minuteStart = dayStart.add(Duration(minutes: minuteOfDay));
    final minuteEnd = minuteStart.add(const Duration(minutes: 1));
    for (final entry in sorted.reversed) {
      final start = entry.startAt;
      final end = entry.endAt ?? DateTime.now();
      if (start.isBefore(minuteEnd) && end.isAfter(minuteStart)) {
        return entry;
      }
    }
    return null;
  }

  void _showTagDetails(BuildContext context, Tag tag) {
    final tagActivities = activities.where((e) => e.tagId == tag.id).toList()
      ..sort((a, b) => a.startAt.compareTo(b.startAt));

    String hhmm(DateTime dt) =>
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    String durationStr(int minutes) {
      if (minutes >= 60) {
        final h = minutes ~/ 60;
        final m = minutes % 60;
        return m == 0 ? '${h}h' : '${h}h${m.toString().padLeft(2, '0')}m';
      }
      return '${minutes}m';
    }

    final totalMinutes = tagActivities
        .where((e) => e.endAt != null)
        .fold<int>(0, (sum, e) => sum + e.duration.inMinutes);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tag.name),
        content: tagActivities.isEmpty
            ? const Text('このタグの活動はありません')
            : SizedBox(
                width: double.maxFinite,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.5,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: tagActivities.length + 1,
                    separatorBuilder: (_, __) => const Divider(height: 12),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '合計 ${durationStr(totalMinutes)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        );
                      }
                      final entry = tagActivities[index - 1];
                      final endTime = entry.endAt ?? DateTime.now();
                      final minutes = entry.duration.inMinutes;
                      final note = entry.note.trim();
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Color(tag.colorValue),
                            shape: BoxShape.circle,
                          ),
                        ),
                        title: Text(
                          '${hhmm(entry.startAt)} - ${entry.endAt == null ? '現在' : hhmm(endTime)}',
                        ),
                        subtitle: note.isEmpty
                            ? null
                            : Text(
                                note,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                        trailing: Text(
                          durationStr(minutes),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onTap: () => showActivityNoteEditor(
                          context,
                          entry: entry,
                          tag: tag,
                        ),
                      );
                    },
                  ),
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
  }

  void _showTodayTagOverview(BuildContext context) {
    final tagById = <int, Tag>{for (final tag in tags) tag.id: tag};
    final byTagId = <int, int>{};
    for (final entry in activities.where((e) => e.endAt != null)) {
      byTagId[entry.tagId] =
          (byTagId[entry.tagId] ?? 0) + entry.duration.inMinutes;
    }
    final tagIds = byTagId.keys.toList()
      ..sort((a, b) => (byTagId[b] ?? 0).compareTo(byTagId[a] ?? 0));

    String durationStr(int minutes) {
      if (minutes >= 60) {
        final h = minutes ~/ 60;
        final m = minutes % 60;
        return m == 0 ? '${h}h' : '${h}h${m.toString().padLeft(2, '0')}m';
      }
      return '${minutes}m';
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('今日の活動（タグ別）'),
        content: tagIds.isEmpty
            ? const Text('記録がありません')
            : SizedBox(
                width: double.maxFinite,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.5,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: tagIds.length,
                    separatorBuilder: (_, __) => const Divider(height: 12),
                    itemBuilder: (context, index) {
                      final tagId = tagIds[index];
                      final tag = tagById[tagId] ??
                          Tag(
                            id: 0,
                            name: '未定',
                            direction: TagDirection.stabilize,
                            colorValue: 0xFF666666,
                          );
                      final minutes = byTagId[tagId] ?? 0;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Color(tag.colorValue),
                            shape: BoxShape.circle,
                          ),
                        ),
                        title: Text(tag.name),
                        trailing: Text(
                          durationStr(minutes),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          _showTagDetails(context, tag);
                        },
                      );
                    },
                  ),
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
  }
}

class DailyActivityPiePainter extends CustomPainter {
  DailyActivityPiePainter({required this.activities, required this.tags});

  final List<ActivityEntry> activities;
  final List<Tag> tags;
  static const int _minutesPerDay = 24 * 60;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) * 0.48;
    final strokePaint = Paint()
      ..color = Colors.black12
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final sliceBorderPaint = Paint()
      ..color = Colors.white.withAlpha(128)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;

    canvas.drawCircle(center, radius, strokePaint);

    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final tagById = <int, Tag>{for (final tag in tags) tag.id: tag};
    final sorted = activities.toList()
      ..sort((a, b) => a.startAt.compareTo(b.startAt));

    final arcRect = Rect.fromCircle(center: center, radius: radius);
    for (final entry in sorted) {
      final clampedStart = entry.startAt.isBefore(dayStart)
          ? dayStart
          : (entry.startAt.isAfter(dayEnd) ? dayEnd : entry.startAt);
      final rawEnd = entry.endAt ?? DateTime.now();
      final clampedEnd = rawEnd.isBefore(dayStart)
          ? dayStart
          : (rawEnd.isAfter(dayEnd) ? dayEnd : rawEnd);
      if (!clampedEnd.isAfter(clampedStart)) continue;

      final startMinutes = clampedStart.difference(dayStart).inMilliseconds /
          const Duration(minutes: 1).inMilliseconds;
      final endMinutes = clampedEnd.difference(dayStart).inMilliseconds /
          const Duration(minutes: 1).inMilliseconds;
      final durationMinutes = endMinutes - startMinutes;
      if (durationMinutes <= 0) continue;

      final startAngle = -pi / 2 + (startMinutes / _minutesPerDay) * 2 * pi;
      final sweepAngle = max(
        (durationMinutes / _minutesPerDay) * 2 * pi,
        (1 / _minutesPerDay) * 2 * pi,
      );

      final tag = tagById[entry.tagId];
      final fillPaint = Paint()
        ..color =
            (tag != null ? Color(tag.colorValue) : Colors.grey).withAlpha(220)
        ..style = PaintingStyle.fill;

      canvas.drawArc(arcRect, startAngle, sweepAngle, true, fillPaint);
      canvas.drawArc(arcRect, startAngle, sweepAngle, true, sliceBorderPaint);
    }

    final innerRadius = radius * 0.55;
    final innerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, innerRadius, innerPaint);

    const weekdays = ['月', '火', '水', '木', '金', '土', '日'];
    final weekday = weekdays[(now.weekday - 1).clamp(0, 6)];
    final centerText = '${now.year}年${now.month}月${now.day}日\n$weekday曜日';

    final textPainter = TextPainter(
      text: TextSpan(
        text: centerText,
        style: const TextStyle(
          color: Colors.black87,
          fontSize: 11,
          fontWeight: FontWeight.bold,
          height: 1.15,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2,
          center.dy - textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant DailyActivityPiePainter oldDelegate) {
    return oldDelegate.activities != activities || oldDelegate.tags != tags;
  }
}
