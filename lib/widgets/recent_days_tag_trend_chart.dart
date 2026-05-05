import 'dart:math';

import 'package:flutter/material.dart';

import '../models/activity_entry.dart';
import '../models/tag.dart';

class RecentDaysTagTrendChart extends StatelessWidget {
  const RecentDaysTagTrendChart({
    super.key,
    required this.dates,
    required this.tags,
    required this.activitiesByDate,
    this.onTapDate,
  });

  final List<DateTime> dates;
  final List<Tag> tags;
  final Map<DateTime, List<ActivityEntry>> activitiesByDate;
  final ValueChanged<DateTime>? onTapDate;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final painter = _RecentDaysTagTrendPainter(
          dates: dates,
          tags: tags,
          activitiesByDate: activitiesByDate,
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

class _RecentDaysTagTrendPainter extends CustomPainter {
  _RecentDaysTagTrendPainter({
    required this.dates,
    required this.tags,
    required this.activitiesByDate,
  });

  final List<DateTime> dates;
  final List<Tag> tags;
  final Map<DateTime, List<ActivityEntry>> activitiesByDate;

  static const double _leftGutter = 44;
  static const double _topGutter = 18;
  static const double _rightGutter = 12;
  static const double _bottomGutter = 26;

  Rect _plotRect(Size size) {
    return Rect.fromLTWH(
      _leftGutter,
      _topGutter,
      max(0, size.width - _leftGutter - _rightGutter),
      max(0, size.height - _topGutter - _bottomGutter),
    );
  }

  DateTime? dateForTap(Size size, Offset position) {
    if (dates.isEmpty) return null;
    final rect = _plotRect(size);
    if (!rect.inflate(18).contains(position)) return null;
    if (dates.length == 1) return dates.first;

    final t = ((position.dx - rect.left) / rect.width).clamp(0.0, 1.0);
    final index = (t * (dates.length - 1)).round().clamp(0, dates.length - 1);
    return dates[index];
  }

  Map<int, List<int>> _minutesSeries() {
    final byTagId = <int, List<int>>{};
    for (final tag in tags) {
      byTagId[tag.id] = List.filled(dates.length, 0);
    }

    for (int i = 0; i < dates.length; i++) {
      final date = dates[i];
      final entries = (activitiesByDate[date] ?? const <ActivityEntry>[])
          .where((e) => e.endAt != null)
          .toList();

      for (final entry in entries) {
        final list = byTagId[entry.tagId];
        if (list == null) continue;
        list[i] += entry.duration.inMinutes;
      }
    }
    return byTagId;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = _plotRect(size);
    if (rect.width <= 0 || rect.height <= 0) return;

    final series = _minutesSeries();
    final activeTagIds = <int>[];
    for (final tag in tags) {
      final data = series[tag.id] ?? const <int>[];
      if (data.any((m) => m > 0)) activeTagIds.add(tag.id);
    }

    // Axes/grid
    final gridPaint = Paint()
      ..color = Colors.black12
      ..strokeWidth = 1;
    final axisPaint = Paint()
      ..color = Colors.black26
      ..strokeWidth = 1.4;

    canvas.drawLine(Offset(rect.left, rect.bottom),
        Offset(rect.right, rect.bottom), axisPaint);
    canvas.drawLine(
        Offset(rect.left, rect.top), Offset(rect.left, rect.bottom), axisPaint);

    int maxMinutes = 0;
    for (final tagId in activeTagIds) {
      for (final m in (series[tagId] ?? const <int>[])) {
        if (m > maxMinutes) maxMinutes = m;
      }
    }
    final maxHours = max(1, (maxMinutes / 60).ceil());

    // horizontal grid + y labels (hours)
    for (int h = 0; h <= maxHours; h++) {
      final y = rect.bottom - (h / maxHours) * rect.height;
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), gridPaint);

      final tp = TextPainter(
        text: TextSpan(
          text: '$h',
          style: const TextStyle(color: Colors.black54, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(rect.left - tp.width - 6, y - tp.height / 2));
    }

    // x grid + labels (MM/DD)
    if (dates.length > 1) {
      for (int i = 0; i < dates.length; i++) {
        final x = rect.left + (i / (dates.length - 1)) * rect.width;
        canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), gridPaint);

        final date = dates[i];
        final label = '${date.month}/${date.day}';
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: const TextStyle(color: Colors.black54, fontSize: 11),
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
        )..layout();
        tp.paint(canvas, Offset(x - tp.width / 2, rect.bottom + 4));
      }
    } else {
      final date = dates.first;
      final label = '${date.month}/${date.day}';
      final tp = TextPainter(
        text: TextSpan(
            text: label,
            style: const TextStyle(color: Colors.black54, fontSize: 11)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas,
          Offset(rect.left + rect.width / 2 - tp.width / 2, rect.bottom + 4));
    }

    if (activeTagIds.isEmpty) {
      final tp = TextPainter(
        text: const TextSpan(
          text: '記録がありません',
          style: TextStyle(color: Colors.black54, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
          canvas,
          Offset(
              rect.center.dx - tp.width / 2, rect.center.dy - tp.height / 2));
      return;
    }

    final tagById = <int, Tag>{for (final tag in tags) tag.id: tag};

    // Draw polylines per tag
    for (final tagId in activeTagIds) {
      final tag = tagById[tagId]!;
      final data = series[tagId]!;

      final color = Color(tag.colorValue);
      final linePaint = Paint()
        ..color = color
        ..strokeWidth = 2.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final path = Path();
      for (int i = 0; i < dates.length; i++) {
        final x = rect.left +
            (dates.length == 1 ? 0.5 : (i / (dates.length - 1))) * rect.width;
        final y = rect.bottom - ((data[i] / 60) / maxHours) * rect.height;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, linePaint);

      // markers
      final markerPaint = Paint()..color = color.withAlpha(220);
      for (int i = 0; i < dates.length; i++) {
        final x = rect.left +
            (dates.length == 1 ? 0.5 : (i / (dates.length - 1))) * rect.width;
        final y = rect.bottom - ((data[i] / 60) / maxHours) * rect.height;
        canvas.drawCircle(Offset(x, y), 3.2, markerPaint);
        canvas.drawCircle(
            Offset(x, y),
            3.2,
            Paint()
              ..color = Colors.white.withAlpha(180)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RecentDaysTagTrendPainter oldDelegate) {
    return oldDelegate.dates != dates ||
        oldDelegate.tags != tags ||
        oldDelegate.activitiesByDate != activitiesByDate;
  }
}
