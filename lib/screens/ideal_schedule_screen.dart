import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/ideal_schedule.dart';
import '../models/tag.dart';
import '../state/app_state.dart';
import '../widgets/ideal_schedule_timeline_pie_chart.dart';
import 'tag_management_screen.dart';

class IdealScheduleScreen extends StatefulWidget {
  const IdealScheduleScreen({super.key});

  @override
  State<IdealScheduleScreen> createState() => _IdealScheduleScreenState();
}

class _IdealScheduleScreenState extends State<IdealScheduleScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;

  final List<String> _dayNames = ['月', '火', '水', '木', '金', '土', '日'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 7, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('理想のスケジュール'),
        centerTitle: true,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          tabs: _dayNames.map((day) => Tab(text: day)).toList(),
          indicatorColor: Theme.of(context).colorScheme.primary,
          labelColor: Theme.of(context).colorScheme.primary,
          unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: List.generate(7, (index) {
          final day = index + 1;
          final schedules = state.getIdealSchedulesForDay(day)
            ..sort((a, b) => (a.startHour * 60 + a.startMinute)
                .compareTo(b.startHour * 60 + b.startMinute));

          return Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('${_dayNames[index]}曜日の理想スケジュール',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 480,
                    child: schedules.isEmpty
                        ? const Center(child: Text('スケジュールが設定されていません'))
                        : IdealScheduleTimelinePieChart(
                            schedules: schedules,
                            tags: state.tags,
                            dayOfWeek: day,
                          ),
                  ),
                  const SizedBox(height: 16),
                  const Text('詳細',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 8),
                  if (schedules.isEmpty)
                    const Center(child: Text('スケジュールが設定されていません'))
                  else
                    ListView.separated(
                      itemCount: schedules.length,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      separatorBuilder: (_, __) => const Divider(height: 20),
                      itemBuilder: (context, index) {
                        final schedule = schedules[index];
                        final startTotalMinutes =
                            schedule.startHour * 60 + schedule.startMinute;
                        final endTotalMinutes =
                            startTotalMinutes + schedule.durationMinutes;
                        final endHour = (endTotalMinutes ~/ 60) % 24;
                        final endMinute = endTotalMinutes % 60;
                        final endLabel =
                            '${endHour.toString().padLeft(2, '0')}:${endMinute.toString().padLeft(2, '0')}'
                            '${endTotalMinutes >= 24 * 60 ? ' (翌日)' : ''}';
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
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          child: ExpansionTile(
                            tilePadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 6),
                            childrenPadding:
                                const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            leading: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Color(tag.colorValue),
                                shape: BoxShape.circle,
                              ),
                            ),
                            title: Text(
                              tag.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              '${schedule.startHour.toString().padLeft(2, '0')}:${schedule.startMinute.toString().padLeft(2, '0')} - $endLabel',
                            ),
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '開始 ${schedule.startHour.toString().padLeft(2, '0')}:${schedule.startMinute.toString().padLeft(2, '0')} / 終了 $endLabel / ${schedule.durationMinutes}分',
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  IconButton(
                                    tooltip: '編集',
                                    icon: const Icon(Icons.edit),
                                    onPressed: () async {
                                      final updated =
                                          await showDialog<IdealSchedule?>(
                                        context: context,
                                        builder: (context) =>
                                            IdealScheduleDialog(
                                          dayOfWeek: day,
                                          availableTags: state.tags,
                                          schedule: schedule,
                                        ),
                                      );
                                      if (updated != null) {
                                        state
                                            .removeIdealScheduleEntry(schedule);
                                        state.addIdealSchedule(updated);
                                      }
                                    },
                                  ),
                                  IconButton(
                                    tooltip: '削除',
                                    icon: const Icon(Icons.delete),
                                    onPressed: () => state
                                        .removeIdealScheduleEntry(schedule),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 90),
                ],
              ),
            ),
          );
        }),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final dayOfWeek = _tabController.index + 1;
          final newSchedule = await showDialog<IdealSchedule?>(
            context: context,
            builder: (context) => IdealScheduleDialog(
                dayOfWeek: dayOfWeek, availableTags: state.tags),
          );
          if (newSchedule != null) {
            state.addIdealSchedule(newSchedule);
          }
        },
        label: const Text('スケジュールを追加'),
        icon: const Icon(Icons.add),
      ),
    );
  }
}

class IdealScheduleDialog extends StatefulWidget {
  const IdealScheduleDialog(
      {super.key,
      required this.dayOfWeek,
      required this.availableTags,
      this.schedule});

  final int dayOfWeek;
  final List<Tag> availableTags;
  final IdealSchedule? schedule;

  @override
  State<IdealScheduleDialog> createState() => _IdealScheduleDialogState();
}

class _IdealScheduleDialogState extends State<IdealScheduleDialog> {
  final _formKey = GlobalKey<FormState>();
  Tag? _selectedTag;
  late final TextEditingController _startHourController;
  late final TextEditingController _startMinuteController;
  late final TextEditingController _endHourController;
  late final TextEditingController _endMinuteController;
  late final TextEditingController _durationController;

  int get _startHour => int.tryParse(_startHourController.text) ?? 9;
  int get _startMinute => int.tryParse(_startMinuteController.text) ?? 0;
  int get _endHour => int.tryParse(_endHourController.text) ?? 10;
  int get _endMinute => int.tryParse(_endMinuteController.text) ?? 0;
  int get _durationMinutes => int.tryParse(_durationController.text) ?? 60;

  bool get _validStart =>
      _startHour >= 0 &&
      _startHour <= 23 &&
      _startMinute >= 0 &&
      _startMinute <= 59;
  bool get _validEnd =>
      _endHour >= 0 && _endHour <= 23 && _endMinute >= 0 && _endMinute <= 59;

  void _updateDuration() {
    if (!_validStart || !_validEnd) return;
    final startTotal = _startHour * 60 + _startMinute;
    final endTotal = _endHour * 60 + _endMinute;
    final duration = endTotal - startTotal;
    if (duration > 0) {
      _durationController.text = duration.toString();
    }
  }

  void _updateEndTime() {
    if (!_validStart) return;
    final startTotal = _startHour * 60 + _startMinute;
    final endTotal = startTotal + _durationMinutes;
    final endHour = endTotal ~/ 60;
    final endMinute = endTotal % 60;
    if (endHour <= 23) {
      _endHourController.text = endHour.toString().padLeft(2, '0');
      _endMinuteController.text = endMinute.toString().padLeft(2, '0');
    }
  }

  void _setPresetDuration(int minutes) {
    _durationController.text = minutes.toString();
    _updateEndTime();
  }

  bool get _canSubmit {
    final formValid = _formKey.currentState?.validate() ?? false;
    if (!formValid) return false;
    return _durationMinutes > 0 &&
        (_endHour * 60 + _endMinute) > (_startHour * 60 + _startMinute);
  }

  @override
  void initState() {
    super.initState();
    _selectedTag =
        widget.availableTags.isNotEmpty ? widget.availableTags.first : null;

    if (widget.schedule != null) {
      final schedule = widget.schedule!;
      _selectedTag = widget.availableTags.firstWhere(
        (tag) => tag.id == schedule.tagId,
        orElse: () => widget.availableTags.first,
      );
      _startHourController =
          TextEditingController(text: schedule.startHour.toString());
      _startMinuteController =
          TextEditingController(text: schedule.startMinute.toString());

      // 終了時間を計算
      final startTotal = schedule.startHour * 60 + schedule.startMinute;
      final endTotal = startTotal + schedule.durationMinutes;
      final endHour = endTotal ~/ 60;
      final endMinute = endTotal % 60;

      _endHourController = TextEditingController(text: endHour.toString());
      _endMinuteController = TextEditingController(text: endMinute.toString());
      _durationController =
          TextEditingController(text: schedule.durationMinutes.toString());
    } else {
      _startHourController = TextEditingController(text: '9');
      _startMinuteController = TextEditingController(text: '0');
      _endHourController = TextEditingController(text: '10');
      _endMinuteController = TextEditingController(text: '0');
      _durationController = TextEditingController(text: '60');
    }
  }

  @override
  void dispose() {
    _startHourController.dispose();
    _startMinuteController.dispose();
    _endHourController.dispose();
    _endMinuteController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('スケジュールを追加',
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  if (widget.availableTags.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('先にタグを追加してください。'),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<Tag>(
                          value: _selectedTag,
                          items: widget.availableTags.map((tag) {
                            return DropdownMenuItem(
                              value: tag,
                              child: Row(
                                children: [
                                  Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: Color(tag.colorValue),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(tag.name),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedTag = value;
                            });
                          },
                          validator: (value) =>
                              value == null ? 'タグを選択してください' : null,
                          decoration: const InputDecoration(
                            labelText: 'タグ',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () async {
                              final newTag = await showDialog<Tag?>(
                                context: context,
                                builder: (context) => const TagDialog(),
                              );
                              if (newTag != null && mounted) {
                                // ignore: use_build_context_synchronously
                                final state = context.read<AppState>();
                                await state.addTag(newTag);
                                if (mounted) {
                                  setState(() {
                                    _selectedTag = newTag;
                                    widget.availableTags.add(newTag);
                                  });
                                }
                              }
                            },
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('新しいタグ'),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 16),
                  const Text('開始時間',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          keyboardType: TextInputType.numberWithOptions(
                              signed: false, decimal: false),
                          decoration: const InputDecoration(
                              labelText: '時', border: OutlineInputBorder()),
                          controller: _startHourController,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(2),
                          ],
                          onChanged: (_) {
                            setState(() {
                              _updateEndTime();
                            });
                          },
                          validator: (value) {
                            final hour = int.tryParse(value ?? '');
                            if (hour == null || hour < 0 || hour > 23) {
                              return '0-23';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          keyboardType: TextInputType.numberWithOptions(
                              signed: false, decimal: false),
                          decoration: const InputDecoration(
                              labelText: '分', border: OutlineInputBorder()),
                          controller: _startMinuteController,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(2),
                          ],
                          onChanged: (_) {
                            setState(() {
                              _updateEndTime();
                            });
                          },
                          validator: (value) {
                            final minute = int.tryParse(value ?? '');
                            if (minute == null || minute < 0 || minute > 59) {
                              return '0-59';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('終了時間',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          keyboardType: TextInputType.numberWithOptions(
                              signed: false, decimal: false),
                          decoration: const InputDecoration(
                              labelText: '時', border: OutlineInputBorder()),
                          controller: _endHourController,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(2),
                          ],
                          onChanged: (_) {
                            setState(() {
                              _updateDuration();
                            });
                          },
                          validator: (value) {
                            final hour = int.tryParse(value ?? '');
                            if (hour == null || hour < 0 || hour > 23) {
                              return '0-23';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          keyboardType: TextInputType.numberWithOptions(
                              signed: false, decimal: false),
                          decoration: const InputDecoration(
                              labelText: '分', border: OutlineInputBorder()),
                          controller: _endMinuteController,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(2),
                          ],
                          onChanged: (_) {
                            setState(() {
                              _updateDuration();
                            });
                          },
                          validator: (value) {
                            final minute = int.tryParse(value ?? '');
                            if (minute == null || minute < 0 || minute > 59) {
                              return '0-59';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('所要時間',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  TextFormField(
                    keyboardType: TextInputType.numberWithOptions(
                        signed: false, decimal: false),
                    decoration: const InputDecoration(
                        labelText: '分', border: OutlineInputBorder()),
                    controller: _durationController,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    onChanged: (_) {
                      setState(() {
                        _updateEndTime();
                      });
                    },
                    validator: (value) {
                      final duration = int.tryParse(value ?? '');
                      if (duration == null || duration <= 0) return '1以上';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  const Text('よくある時間',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton(
                        onPressed: () => setState(() => _setPresetDuration(30)),
                        child: const Text('30分'),
                      ),
                      ElevatedButton(
                        onPressed: () => setState(() => _setPresetDuration(60)),
                        child: const Text('1時間'),
                      ),
                      ElevatedButton(
                        onPressed: () => setState(() => _setPresetDuration(90)),
                        child: const Text('1.5時間'),
                      ),
                      ElevatedButton(
                        onPressed: () =>
                            setState(() => _setPresetDuration(120)),
                        child: const Text('2時間'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('キャンセル'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          if (!_canSubmit) {
                            _formKey.currentState?.validate();
                            return;
                          }
                          final schedule = IdealSchedule(
                            dayOfWeek: widget.dayOfWeek,
                            tagId: _selectedTag!.id,
                            startHour: _startHour,
                            startMinute: _startMinute,
                            durationMinutes: _durationMinutes,
                          );
                          Navigator.of(context).pop(schedule);
                        },
                        child: const Text('追加'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PieChart extends StatelessWidget {
  const PieChart({
    super.key,
    required this.values,
    required this.labels,
    this.colors,
    this.showTimeAxis = false,
    this.showValueText = true,
  });

  final List<int> values;
  final List<String> labels;
  final List<Color>? colors;
  final bool showTimeAxis;
  final bool showValueText;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return CustomPaint(
          size: Size(constraints.maxWidth, constraints.maxHeight),
          painter: PieChartPainter(
            values: values,
            labels: labels,
            colors: colors ?? _generateColors(values.length),
            showTimeAxis: showTimeAxis,
            showValueText: showValueText,
          ),
        );
      },
    );
  }

  static List<Color> _generateColors(int count) {
    final colors = [
      Colors.blue,
      Colors.red,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.cyan,
      Colors.pink,
    ];
    return List.generate(count, (i) => colors[i % colors.length]);
  }
}

class PieChartPainter extends CustomPainter {
  PieChartPainter({
    required this.values,
    required this.labels,
    required this.colors,
    this.showTimeAxis = false,
    this.showValueText = true,
  });

  final List<int> values;
  final List<String> labels;
  final List<Color> colors;
  final bool showTimeAxis;
  final bool showValueText;

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<int>(0, (sum, val) => sum + val);
    if (total == 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) * 0.35;

    // 外周に時間表示（24時間）- 理想スケジュール画面のみ
    if (showTimeAxis) {
      for (int hour = 0; hour < 24; hour++) {
        final angle = (hour / 24) * 2 * pi - pi / 2;
        final tickRadius = radius + 25;
        final textRadius = radius + 45;

        // 時間ラベル
        final textPainter = TextPainter(
          text: TextSpan(
            text: '$hour',
            style: const TextStyle(
                color: Colors.black54,
                fontSize: 12,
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

        // 外周の刻み線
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
              ..color = Colors.black38
              ..strokeWidth = 1.5);
      }
    }

    // 円グラフを描画
    double currentAngle = -pi / 2;
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      final sliceAngle = (value / total) * 2 * pi;

      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.fill;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        currentAngle,
        sliceAngle,
        true,
        paint,
      );

      // ラベルを外側に配置
      final labelAngle = currentAngle + sliceAngle / 2;
      final labelRadius = radius + 75;
      final labelOffset = Offset(
        center.dx + labelRadius * cos(labelAngle),
        center.dy + labelRadius * sin(labelAngle),
      );

      if (value > 0) {
        // 時間を分和時間形式に変換
        final hours = value ~/ 60;
        final minutes = value % 60;
        final timeStr = hours > 0
            ? (minutes > 0 ? '${hours}h${minutes}m' : '${hours}h')
            : '${minutes}m';

        final textPainter = TextPainter(
          text: TextSpan(
            text: showValueText ? '${labels[i]}\n$timeStr' : labels[i],
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
        )..layout();

        // リーダーライン
        final lineStart = Offset(
          center.dx + radius * cos(labelAngle),
          center.dy + radius * sin(labelAngle),
        );
        final lineEnd = Offset(
          center.dx + (radius + 60) * cos(labelAngle),
          center.dy + (radius + 60) * sin(labelAngle),
        );
        canvas.drawLine(
            lineStart,
            lineEnd,
            Paint()
              ..color = Colors.black54
              ..strokeWidth = 2);

        textPainter.paint(
          canvas,
          Offset(labelOffset.dx - textPainter.width / 2,
              labelOffset.dy - textPainter.height / 2),
        );
      }

      currentAngle += sliceAngle;
    }
  }

  @override
  bool shouldRepaint(covariant PieChartPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.labels != labels ||
        oldDelegate.colors != colors ||
        oldDelegate.showTimeAxis != showTimeAxis ||
        oldDelegate.showValueText != showValueText;
  }
}
