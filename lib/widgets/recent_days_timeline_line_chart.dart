import 'dart:math';

import 'package:flutter/material.dart';

import '../models/activity_entry.dart';
import '../models/tag.dart';

class RecentDaysTimelineLineChart extends StatelessWidget {
  const RecentDaysTimelineLineChart({
    super.key,
    required this.dates,
    required this.activitiesByDate,
    required this.tags,
    this.onTapDate,
  });

  final List<DateTime> dates;
  final Map<DateTime, List<ActivityEntry>> activitiesByDate;
  final List<Tag> tags;
  final ValueChanged<DateTime>? onTapDate;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final painter = _RecentDaysTimelinePainter(
          dates: dates,
          activitiesByDate: activitiesByDate,
          tags: tags,
        );

        final child = CustomPaint(size: size, painter: painter);
        if (onTapDate == null) return child;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final date = painter.dateForTap(size, details.localPosition);
            if (date != null) onTapDate!(date);
          },
          child: child,
        );
      },
    );
  }
}

class _Segment {
  const _Segment({
    required this.startMinutes,
    required this.endMinutes,
    required this.color,
  });

  final int startMinutes;
  final int endMinutes;
  final Color color;
}

class _RecentDaysTimelinePainter extends CustomPainter {
  _RecentDaysTimelinePainter({
    required this.dates,
    required this.activitiesByDate,
    required this.tags,
  });

  final List<DateTime> dates;
  final Map<DateTime, List<ActivityEntry>> activitiesByDate;
  final List<Tag> tags;

  static const int _minutesPerDay = 24 * 60;

  static const double _leftGutter = 64;
  static const double _topGutter = 22;
  static const double _rightGutter = 12;
  static const double _bottomGutter = 22;

  DateTime? dateForTap(Size size, Offset position) {
    final chartRect = Rect.fromLTWH(
      _leftGutter,
      _topGutter,
      max(0, size.width - _leftGutter - _rightGutter),
      max(0, size.height - _topGutter - _bottomGutter),
    );
    if (!chartRect.inflate(18).contains(position)) return null;
    if (dates.isEmpty) return null;

    final rowHeight = chartRect.height / dates.length;
    final localY =
        (position.dy - chartRect.top).clamp(0.0, chartRect.height - 0.001);
    final index = (localY / rowHeight).floor().clamp(0, dates.length - 1);
    return dates[index];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final chartRect = Rect.fromLTWH(
      _leftGutter,
      _topGutter,
      max(0, size.width - _leftGutter - _rightGutter),
      max(0, size.height - _topGutter - _bottomGutter),
    );

    final gridPaint = Paint()
      ..color = Colors.black12
      ..strokeWidth = 1;

    // Hour grid lines + labels
    for (int hour = 0; hour <= 24; hour += 3) {
      final x = chartRect.left + (hour / 24) * chartRect.width;
      canvas.drawLine(
          Offset(x, chartRect.top), Offset(x, chartRect.bottom), gridPaint);

      final tp = TextPainter(
        text: TextSpan(
          text: '$hour',
          style: const TextStyle(
              color: Colors.black54, fontSize: 11, fontWeight: FontWeight.w600),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, chartRect.top - tp.height - 4));
    }

    if (dates.isEmpty) return;

    final tagById = <int, Tag>{for (final tag in tags) tag.id: tag};
    final rowHeight = chartRect.height / dates.length;
    final lineWidth = min(10.0, max(5.0, rowHeight * 0.28));

    final labelStyle = const TextStyle(
        color: Colors.black87, fontSize: 12, fontWeight: FontWeight.bold);
    final baselinePaint = Paint()
      ..color = Colors.black12
      ..strokeWidth = 1;

    for (int i = 0; i < dates.length; i++) {
      final date = dates[i];
      final y = chartRect.top + (i + 0.5) * rowHeight;

      // Day baseline
      canvas.drawLine(
          Offset(chartRect.left, y), Offset(chartRect.right, y), baselinePaint);

      // Day label (MM/DD)
      final labelTp = TextPainter(
        text: TextSpan(text: '${date.month}/${date.day}', style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      labelTp.paint(
        canvas,
        Offset(_leftGutter - labelTp.width - 10, y - labelTp.height / 2),
      );

      final raw = (activitiesByDate[date] ?? const <ActivityEntry>[]).toList()
        ..sort((a, b) => a.startAt.compareTo(b.startAt));

      final dayStart = DateTime(date.year, date.month, date.day);
      final dayEnd = dayStart.add(const Duration(days: 1));
      final segments = <_Segment>[];

      for (final entry in raw) {
        final start =
            entry.startAt.isBefore(dayStart) ? dayStart : entry.startAt;
        final rawEnd = entry.endAt ?? DateTime.now();
        final end = rawEnd.isAfter(dayEnd) ? dayEnd : rawEnd;
        if (!end.isAfter(start)) continue;

        final startMinutes =
            start.difference(dayStart).inMinutes.clamp(0, _minutesPerDay);
        final endMinutes =
            end.difference(dayStart).inMinutes.clamp(0, _minutesPerDay);
        if (endMinutes <= startMinutes) continue;

        final tag = tagById[entry.tagId];
        final color = tag != null ? Color(tag.colorValue) : Colors.grey;
        segments.add(_Segment(
            startMinutes: startMinutes, endMinutes: endMinutes, color: color));
      }

      // Draw segments as line pieces (折れ線の「遷移」)
      for (int s = 0; s < segments.length; s++) {
        final seg = segments[s];
        final x1 = chartRect.left +
            (seg.startMinutes / _minutesPerDay) * chartRect.width;
        final x2 = chartRect.left +
            (seg.endMinutes / _minutesPerDay) * chartRect.width;

        final paint = Paint()
          ..color = seg.color
          ..strokeWidth = lineWidth
          ..strokeCap = StrokeCap.round;

        canvas.drawLine(Offset(x1, y), Offset(x2, y), paint);

        // Transition marker at start
        canvas.drawCircle(Offset(x1, y), lineWidth * 0.55,
            Paint()..color = seg.color.withAlpha(220));

        // Small marker at end (except last) to show "変わった" point
        canvas.drawCircle(
            Offset(x2, y), lineWidth * 0.38, Paint()..color = Colors.black26);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RecentDaysTimelinePainter oldDelegate) {
    return oldDelegate.dates != dates ||
        oldDelegate.activitiesByDate != activitiesByDate ||
        oldDelegate.tags != tags;
  }
}
