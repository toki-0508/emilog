import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/activity_entry.dart';
import '../models/tag.dart';
import '../state/app_state.dart';

Future<void> showActivityNoteEditor(
  BuildContext context, {
  required ActivityEntry entry,
  required Tag tag,
}) async {
  final state = context.read<AppState>();
  final original = state.activities.firstWhere(
    (e) => e.id == entry.id,
    orElse: () => entry,
  );

  String hhmm(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  final controller = TextEditingController(text: original.note);
  final saved = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final bottomInset = MediaQuery.of(sheetContext).viewInsets.bottom;
      return Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: 16 + bottomInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${tag.name} ${hhmm(entry.startAt)}-${entry.endAt == null ? '現在' : hhmm(entry.endAt!)}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'メモ',
                hintText: 'この活動でやった内容を書く（任意）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(null),
                  child: const Text('キャンセル'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(''),
                  child: const Text('削除'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () =>
                      Navigator.of(sheetContext).pop(controller.text),
                  child: const Text('保存'),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );

  if (saved == null) return;
  state.updateActivityNote(entry.id, saved.trim());
}
