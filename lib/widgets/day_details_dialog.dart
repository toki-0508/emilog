import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/activity_entry.dart';
import '../models/tag.dart';
import '../state/app_state.dart';
import 'activity_note_editor.dart';
import 'day_timeline_pie_chart.dart';

Future<void> showDayDetailsDialog(BuildContext context, DateTime date) async {
  await showDialog<void>(
    context: context,
    builder: (context) {
      final maxHeight = MediaQuery.of(context).size.height * 0.85;
      return Consumer<AppState>(
        builder: (context, state, _) {
          final activities = state.activitiesForDate(date);
          final tagById = <int, Tag>{for (final tag in state.tags) tag.id: tag};
          final dayStart = DateTime(date.year, date.month, date.day);
          final dayEnd = dayStart.add(const Duration(days: 1));

          String hhmm(DateTime dt) =>
              '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

          List<ActivityEntry> normalizedActivities() {
            // その日の範囲外に延びた記録は表示上クランプする（円グラフ/詳細表示の破綻防止）
            return activities
                .map((entry) {
                  final rawEnd = entry.endAt ?? DateTime.now();
                  final start = entry.startAt.isBefore(dayStart)
                      ? dayStart
                      : entry.startAt;
                  final end = rawEnd.isAfter(dayEnd) ? dayEnd : rawEnd;
                  if (!end.isAfter(start)) return null;
                  return ActivityEntry(
                    id: entry.id,
                    tagId: entry.tagId,
                    startAt: start,
                    endAt: end,
                    note: entry.note,
                  );
                })
                .whereType<ActivityEntry>()
                .toList()
              ..sort((a, b) => a.startAt.compareTo(b.startAt));
          }

          final clamped = normalizedActivities();

          final entriesByTagId = <int, List<ActivityEntry>>{};
          for (final entry in clamped) {
            entriesByTagId.putIfAbsent(entry.tagId, () => []).add(entry);
          }

          final tagTotals = <int, int>{};
          for (final kv in entriesByTagId.entries) {
            tagTotals[kv.key] =
                kv.value.fold(0, (sum, e) => sum + e.duration.inMinutes);
          }
          final sortedTagIds = entriesByTagId.keys.toList()
            ..sort((a, b) => (tagTotals[b] ?? 0).compareTo(tagTotals[a] ?? 0));

          String durationStr(int minutes) {
            if (minutes >= 60) {
              final h = minutes ~/ 60;
              final m = minutes % 60;
              return m == 0 ? '${h}h' : '${h}h${m.toString().padLeft(2, '0')}m';
            }
            return '${minutes}m';
          }

          Future<void> editEntryNote(ActivityEntry entry) async {
            final tag = tagById[entry.tagId] ??
                Tag(
                  id: 0,
                  name: '未定',
                  direction: TagDirection.stabilize,
                  colorValue: 0xFF666666,
                );
            await showActivityNoteEditor(context, entry: entry, tag: tag);
          }

          return Dialog(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${state.formatDate(date)} の詳細',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 320,
                      child: clamped.isEmpty
                          ? const Center(child: Text('この日の記録がありません'))
                          : DayTimelinePieChart(
                              date: date,
                              activities: clamped,
                              tags: state.tags,
                              showTimeAxis: false,
                              onTapEntry: editEntryNote,
                            ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'タグ別',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: clamped.isEmpty
                          ? const SizedBox.shrink()
                          : ListView.separated(
                              itemCount: sortedTagIds.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 16),
                              itemBuilder: (context, index) {
                                final tagId = sortedTagIds[index];
                                final list = entriesByTagId[tagId] ??
                                    const <ActivityEntry>[];
                                final tag = tagById[tagId] ??
                                    Tag(
                                      id: 0,
                                      name: '未定',
                                      direction: TagDirection.stabilize,
                                      colorValue: 0xFF666666,
                                    );
                                final total = tagTotals[tagId] ?? 0;
                                return ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  leading: Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: Color(tag.colorValue),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  title: Text(tag.name,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                                  subtitle: Text(
                                      '${list.length}件・合計 ${durationStr(total)}'),
                                  children: list.map((entry) {
                                    final note = entry.note.trim();
                                    final minutes = entry.duration.inMinutes;
                                    return ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                          '${hhmm(entry.startAt)} - ${hhmm(entry.endAt!)}'),
                                      subtitle: note.isEmpty
                                          ? null
                                          : Text(
                                              note,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  color: Colors.black54),
                                            ),
                                      trailing: Text(
                                        durationStr(minutes),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold),
                                      ),
                                      onTap: () => editEntryNote(entry),
                                    );
                                  }).toList(),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('閉じる'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
