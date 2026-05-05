import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/activity_entry.dart';
import '../state/app_state.dart';
import '../widgets/day_details_dialog.dart';
import '../widgets/recent_days_tag_trend_chart.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final today = DateTime.now();
    final days = List.generate(
      5,
      (index) => DateTime(today.year, today.month, today.day)
          .subtract(Duration(days: index + 1)),
    ).reversed.toList();
    final activitiesByDate = <DateTime, List<ActivityEntry>>{};
    for (final date in days) {
      activitiesByDate[date] = state.activitiesForDate(date);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('履歴'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '近日5日のタグ別推移（折れ線）',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              '線をタップすると、その日の詳細（タグ別/メモ編集含む）が開きます。',
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Card(
                elevation: 2,
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: RecentDaysTagTrendChart(
                      dates: days,
                      tags: state.tags,
                      activitiesByDate: activitiesByDate,
                      onTapDate: (date) => showDayDetailsDialog(context, date)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: state.tags.map((tag) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: Color(tag.colorValue),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(tag.name, style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
