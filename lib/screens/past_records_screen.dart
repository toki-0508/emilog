import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../widgets/day_details_dialog.dart';

class PastRecordsScreen extends StatelessWidget {
  const PastRecordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final dates = state.recentDays(7).reversed.toList();
    final totals =
        dates.map((date) => state.totalMinutesForDate(date)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('過去の記録'),
        centerTitle: true,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('過去7日間の詳細',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                itemCount: dates.length,
                separatorBuilder: (_, __) => const Divider(height: 20),
                itemBuilder: (context, index) {
                  final date = dates[index];
                  final minutes = totals[index];
                  return ListTile(
                    title: Text(
                        '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}'),
                    subtitle: Text('合計 $minutes 分'),
                    trailing: Container(
                      width: 40,
                      decoration: BoxDecoration(
                        color: minutes > 0
                            ? Colors.green.withAlpha(51)
                            : Colors.grey.withAlpha(51),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Center(
                        child: Text('$minutes分',
                            style: const TextStyle(fontSize: 12)),
                      ),
                    ),
                    onTap: () => showDayDetailsDialog(context, date),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
