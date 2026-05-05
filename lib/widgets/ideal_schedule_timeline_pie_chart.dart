import 'dart:math';

import 'package:flutter/material.dart';

import '../models/ideal_schedule.dart';
import '../models/tag.dart';

class IdealScheduleTimelinePieChart extends StatelessWidget {
  const IdealScheduleTimelinePieChart({
    super.key,
    required this.schedules,
    required this.tags,
    required this.dayOfWeek,
  });

  final List<IdealSchedule> schedules;
  final List<Tag> tags;
  final int dayOfWeek;
  static const int _minutesPerDay = 24 * 60;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final slices = _buildSlices();

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final tapped = _sliceForTap(size, details.localPosition, slices);
            if (tapped == null) return;
            _showSliceDetails(context, tapped);
          },
          child: CustomPaint(
            size: size,
            painter: _IdealScheduleTimelinePiePainter(
              slices: slices,
              dayOfWeek: dayOfWeek,
            ),
          ),
        );
      },
    );
  }

  List<_Slice> _buildSlices() {
    final tagById = <int, Tag>{for (final tag in tags) tag.id: tag};
    final base = DateTime(2000, 1, 1);
    final dayEnd = base.add(const Duration(days: 1));

    final sorted = schedules.toList()
      ..sort((a, b) => (a.startHour * 60 + a.startMinute)
          .compareTo(b.startHour * 60 + b.startMinute));

    final slices = <_Slice>[];
    for (final schedule in sorted) {
      final start = DateTime(base.year, base.month, base.day,
          schedule.startHour, schedule.startMinute);
      final rawEnd = start.add(Duration(minutes: schedule.durationMinutes));
      final end = rawEnd.isAfter(dayEnd) ? dayEnd : rawEnd;
      if (!end.isAfter(start)) continue;

      final startMinutes =
          start.difference(base).inMinutes.clamp(0, _minutesPerDay);
      final endMinutes =
          end.difference(base).inMinutes.clamp(0, _minutesPerDay);
      if (endMinutes <= startMinutes) continue;

      final tag = tagById[schedule.tagId] ??
          Tag(
            id: 0,
            name: '未定',
            direction: TagDirection.stabilize,
            colorValue: 0xFF666666,
          );

      slices.add(
        _Slice(
          startMinutes: startMinutes,
          endMinutes: endMinutes,
          color: Color(tag.colorValue).withAlpha(217),
          tagName: tag.name,
          start: start,
          end: end,
        ),
      );
    }
    return slices;
  }

  _Slice? _sliceForTap(Size size, Offset position, List<_Slice> slices) {
    if (slices.isEmpty) return null;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) * 0.48;
    final innerRadius = radius * 0.55;

    final dx = position.dx - center.dx;
    final dy = position.dy - center.dy;
    final distance = sqrt(dx * dx + dy * dy);
    if (distance < innerRadius || distance > radius) return null;

    final rawAngle = atan2(dy, dx) + pi / 2;
    final normalizedAngle = rawAngle < 0 ? rawAngle + 2 * pi : rawAngle;
    final minute = (normalizedAngle / (2 * pi) * _minutesPerDay)
        .floor()
        .clamp(0, _minutesPerDay - 1);

    for (final slice in slices.reversed) {
      if (minute >= slice.startMinutes && minute < slice.endMinutes) {
        return slice;
      }
    }
    return null;
  }

  void _showSliceDetails(BuildContext context, _Slice slice) {
    String hhmm(DateTime dt) =>
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    String durationStr(int minutes) {
      final hours = minutes ~/ 60;
      final mins = minutes % 60;
      if (hours > 0) {
        return mins > 0
            ? '${hours}h${mins.toString().padLeft(2, '0')}m'
            : '${hours}h';
      }
      return '${mins}m';
    }

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(slice.tagName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${hhmm(slice.start)} - ${hhmm(slice.end)}'),
            const SizedBox(height: 6),
            Text('所要時間 ${durationStr(slice.endMinutes - slice.startMinutes)}'),
          ],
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

class _Slice {
  const _Slice({
    required this.startMinutes,
    required this.endMinutes,
    required this.color,
    required this.tagName,
    required this.start,
    required this.end,
  });

  final int startMinutes;
  final int endMinutes;
  final Color color;
  final String tagName;
  final DateTime start;
  final DateTime end;
}

class _IdealScheduleTimelinePiePainter extends CustomPainter {
  _IdealScheduleTimelinePiePainter({
    required this.slices,
    required this.dayOfWeek,
  });

  final List<_Slice> slices;
  final int dayOfWeek;

  static const int _minutesPerDay = 24 * 60;
  static const double _minLabelSweep = 0.28;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) * 0.48;
    final innerRadius = radius * 0.55;

    final outlinePaint = Paint()
      ..color = Colors.black12
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius, outlinePaint);
    final totalScheduledMinutes = slices.fold<int>(
      0,
      (sum, slice) => sum + (slice.endMinutes - slice.startMinutes),
    );
    for (final slice in slices) {
      final startAngle =
          -pi / 2 + (slice.startMinutes / _minutesPerDay) * 2 * pi;
      final sweepAngle =
          ((slice.endMinutes - slice.startMinutes) / _minutesPerDay) * 2 * pi;
      final paint = Paint()
        ..color = slice.color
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
        innerRadius: innerRadius,
        slice: slice,
        startAngle: startAngle,
        sweepAngle: sweepAngle,
        totalScheduledMinutes: totalScheduledMinutes,
      );
    }

    if (dayOfWeek == DateTime.now().weekday) {
      _paintCurrentTimeMarker(
        canvas: canvas,
        center: center,
        radius: radius,
        innerRadius: innerRadius,
      );
    }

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
          center.dy - textPainter.height / 2),
    );
  }

  void _paintInnerLabel({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required double innerRadius,
    required _Slice slice,
    required double startAngle,
    required double sweepAngle,
    required int totalScheduledMinutes,
  }) {
    if (sweepAngle < _minLabelSweep || totalScheduledMinutes <= 0) return;

    final midAngle = startAngle + sweepAngle / 2;
    final labelRadius = innerRadius + (radius - innerRadius) * 0.55;
    final labelCenter = Offset(
      center.dx + labelRadius * cos(midAngle),
      center.dy + labelRadius * sin(midAngle),
    );

    final percent =
        ((slice.endMinutes - slice.startMinutes) / totalScheduledMinutes * 100)
            .round();
    final tp = TextPainter(
      text: TextSpan(
        text: '${slice.tagName}\n$percent%',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          height: 1.15,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: max(40, (radius - innerRadius) * 1.6));

    tp.paint(
      canvas,
      Offset(labelCenter.dx - tp.width / 2, labelCenter.dy - tp.height / 2),
    );
  }

  void _paintCurrentTimeMarker({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required double innerRadius,
  }) {
    final now = DateTime.now();
    final minutes = now.hour * 60 + now.minute + now.second / 60;
    final angle = -pi / 2 + (minutes / _minutesPerDay) * 2 * pi;
    final direction = Offset(cos(angle), sin(angle));

    final linePaint = Paint()
      ..color = Colors.blueAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final outerHighlightPaint = Paint()
      ..color = Colors.blueAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    final lineStart = Offset(
      center.dx + innerRadius * direction.dx,
      center.dy + innerRadius * direction.dy,
    );
    final lineEnd = Offset(
      center.dx + (radius + 14) * direction.dx,
      center.dy + (radius + 14) * direction.dy,
    );
    canvas.drawLine(lineStart, lineEnd, linePaint);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius + 2),
      angle - 0.035,
      0.07,
      false,
      outerHighlightPaint,
    );

    canvas.drawCircle(
      lineEnd,
      4,
      Paint()
        ..color = Colors.blueAccent
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _IdealScheduleTimelinePiePainter oldDelegate) {
    return oldDelegate.slices != slices || oldDelegate.dayOfWeek != dayOfWeek;
  }
}
