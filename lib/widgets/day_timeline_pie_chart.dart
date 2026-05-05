import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/activity_entry.dart';
import '../models/tag.dart';

class DayTimelinePieChart extends StatelessWidget {
  const DayTimelinePieChart({
    super.key,
    required this.date,
    required this.activities,
    required this.tags,
    this.showTimeAxis = true,
    this.onTapEntry,
  });

  final DateTime date;
  final List<ActivityEntry> activities;
  final List<Tag> tags;
  final bool showTimeAxis;
  final FutureOr<void> Function(ActivityEntry entry)? onTapEntry;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final painter = DayTimelinePiePainter(
          date: date,
          activities: activities,
          tags: tags,
          showTimeAxis: showTimeAxis,
        );

        Widget child = CustomPaint(size: size, painter: painter);
        if (onTapEntry == null) return child;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final entry = _entryForTap(size, details.localPosition);
            if (entry != null) {
              onTapEntry!(entry);
            }
          },
          child: child,
        );
      },
    );
  }

  ActivityEntry? _entryForTap(Size size, Offset position) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) * 0.42;
    final innerRadius = radius * 0.55;

    final dx = position.dx - center.dx;
    final dy = position.dy - center.dy;
    final distance = sqrt(dx * dx + dy * dy);

    // ラベル付近(外側)もタップとして扱いたいので少し広めに許容する
    if (distance < innerRadius || distance > radius + 120) return null;

    final rawAngle = atan2(dy, dx) + pi / 2;
    final normalizedAngle = rawAngle < 0 ? rawAngle + 2 * pi : rawAngle;
    final second =
        (normalizedAngle / (2 * pi) * (24 * 60 * 60)).floor().clamp(0, 86399);

    final dayStart = DateTime(date.year, date.month, date.day);
    for (final entry in activities.reversed) {
      final startAt = entry.startAt;
      final endAt = entry.endAt ?? DateTime.now();
      final startSecond = startAt.difference(dayStart).inSeconds;
      final endSecond = endAt.difference(dayStart).inSeconds;
      if (second >= startSecond && second < endSecond) return entry;
    }
    return null;
  }
}

class DayTimelinePiePainter extends CustomPainter {
  DayTimelinePiePainter({
    required this.date,
    required this.activities,
    required this.tags,
    required this.showTimeAxis,
  });

  final DateTime date;
  final List<ActivityEntry> activities;
  final List<Tag> tags;
  final bool showTimeAxis;

  static const int _secondsPerDay = 24 * 60 * 60;
  static const double _minLabelSweep = 0.28;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) * 0.42;
    final dayStart = DateTime(date.year, date.month, date.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    final outlinePaint = Paint()
      ..color = Colors.black12
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius, outlinePaint);

    if (showTimeAxis) {
      for (int hour = 0; hour < 24; hour++) {
        final angle = (hour / 24) * 2 * pi - pi / 2;
        final tickRadius = radius + 18;
        final textRadius = radius + 38;

        final tickStart = Offset(
          center.dx + radius * cos(angle),
          center.dy + radius * sin(angle),
        );
        final tickEnd = Offset(
          center.dx + tickRadius * cos(angle),
          center.dy + tickRadius * sin(angle),
        );
        canvas.drawLine(
          tickStart,
          tickEnd,
          Paint()
            ..color = Colors.black26
            ..strokeWidth = 1.2,
        );

        final textPainter = TextPainter(
          text: TextSpan(
            text: '$hour',
            style: const TextStyle(
                color: Colors.black54,
                fontSize: 11,
                fontWeight: FontWeight.w600),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final x = center.dx + textRadius * cos(angle);
        final y = center.dy + textRadius * sin(angle);
        textPainter.paint(
          canvas,
          Offset(x - textPainter.width / 2, y - textPainter.height / 2),
        );
      }
    }

    final tagById = <int, Tag>{for (final tag in tags) tag.id: tag};
    final sorted = activities.toList()
      ..sort((a, b) => a.startAt.compareTo(b.startAt));
    double totalLoggedSeconds = 0;
    for (final entry in sorted) {
      final rawStart = entry.startAt;
      final rawEnd = entry.endAt ?? DateTime.now();
      final start = rawStart.isBefore(dayStart) ? dayStart : rawStart;
      final end = rawEnd.isAfter(dayEnd) ? dayEnd : rawEnd;
      if (!end.isAfter(start)) continue;
      totalLoggedSeconds += end.difference(start).inSeconds;
    }

    for (final entry in sorted) {
      final rawStart = entry.startAt;
      final rawEnd = entry.endAt ?? DateTime.now();
      final start = rawStart.isBefore(dayStart) ? dayStart : rawStart;
      final end = rawEnd.isAfter(dayEnd) ? dayEnd : rawEnd;
      if (!end.isAfter(start)) continue;

      final startMinutes = start
          .difference(dayStart)
          .inSeconds
          .clamp(0, _secondsPerDay)
          .toDouble();
      final endMinutes = end
          .difference(dayStart)
          .inSeconds
          .clamp(0, _secondsPerDay)
          .toDouble();
      final durationMinutes = endMinutes - startMinutes;
      if (durationMinutes <= 0) continue;

      final startAngle = -pi / 2 + (startMinutes / _secondsPerDay) * 2 * pi;
      final sweepAngle = (durationMinutes / _secondsPerDay) * 2 * pi;

      final tag = tagById[entry.tagId];
      final paint = Paint()
        ..color = tag != null
            ? Color(tag.colorValue).withAlpha(217)
            : Colors.grey.withAlpha(153)
        ..style = PaintingStyle.fill;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        true,
        paint,
      );
      _paintInnerLabel(
        canvas: canvas,
        center: center,
        radius: radius,
        innerRadius: radius * 0.55,
        tagName: tag?.name ?? '未定',
        startAngle: startAngle,
        sweepAngle: sweepAngle,
        durationSeconds: durationMinutes,
        totalLoggedSeconds: totalLoggedSeconds,
      );
    }

    final innerRadius = radius * 0.55;
    canvas.drawCircle(
      center,
      innerRadius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
    final textPainter = TextPainter(
      text: const TextSpan(
        text: '24h',
        style: TextStyle(
            color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
        canvas,
        Offset(center.dx - textPainter.width / 2,
            center.dy - textPainter.height / 2));
  }

  void _paintInnerLabel({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required double innerRadius,
    required String tagName,
    required double startAngle,
    required double sweepAngle,
    required double durationSeconds,
    required double totalLoggedSeconds,
  }) {
    if (sweepAngle < _minLabelSweep || totalLoggedSeconds <= 0) return;
    final midAngle = startAngle + sweepAngle / 2;
    final labelRadius = innerRadius + (radius - innerRadius) * 0.55;
    final labelCenter = Offset(
      center.dx + labelRadius * cos(midAngle),
      center.dy + labelRadius * sin(midAngle),
    );
    final percent = ((durationSeconds / totalLoggedSeconds) * 100).round();
    final tp = TextPainter(
      text: TextSpan(
        text: '$tagName\n$percent%',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          height: 1.15,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: max(40, (radius - innerRadius) * 1.6));
    tp.paint(
      canvas,
      Offset(labelCenter.dx - tp.width / 2, labelCenter.dy - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant DayTimelinePiePainter oldDelegate) {
    return oldDelegate.date != date ||
        oldDelegate.activities != activities ||
        oldDelegate.tags != tags ||
        oldDelegate.showTimeAxis != showTimeAxis;
  }
}
