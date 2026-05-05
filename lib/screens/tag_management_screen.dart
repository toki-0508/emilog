import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/tag.dart';
import '../state/app_state.dart';

class TagManagementScreen extends StatelessWidget {
  const TagManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('タグ管理'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('よく使うタグを作成・編集できます。', style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 16),
            Expanded(
              child: state.tags.isEmpty
                  ? const Center(child: Text('タグがありません。新しいタグを追加してください。'))
                  : ListView.separated(
                      itemCount: state.tags.length,
                      separatorBuilder: (_, __) => const Divider(height: 20),
                      itemBuilder: (context, index) {
                        final tag = state.tags[index];
                        return ListTile(
                          leading: CircleAvatar(backgroundColor: Color(tag.colorValue)),
                          title: Text(tag.name),
                          subtitle: Text(tagDirectionLabel(tag.direction)),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () => state.deleteTag(tag.id),
                          ),
                          onTap: () async {
                            final updated = await showDialog<Tag?>(
                              context: context,
                              builder: (context) => TagDialog(tag: tag),
                            );
                            if (updated != null) {
                              state.updateTag(updated);
                            }
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final newTag = await showDialog<Tag?>(
            context: context,
            barrierDismissible: true,
            builder: (context) => const TagDialog(),
          );
          if (newTag != null) {
            await state.addTag(newTag);
          }
        },
        label: const Text('タグを追加'),
        icon: const Icon(Icons.add),
      ),
    );
  }
}

class TagDialog extends StatefulWidget {
  const TagDialog({super.key, this.tag});

  final Tag? tag;

  @override
  State<TagDialog> createState() => _TagDialogState();
}

class _TagDialogState extends State<TagDialog> {
  late final TextEditingController _nameController;
  TagDirection _direction = TagDirection.increase;
  int _colorValue = 0xFF4F46E5;

  static const List<int> _colorOptions = [
    0xFF4F46E5, // Indigo
    0xFF16A34A, // Green
    0xFFB91C1C, // Red
    0xFFEA580C, // Orange
    0xFFD97706, // Amber
    0xFFCA8A04, // Yellow
    0xFF65A30D, // Lime
    0xFF059669, // Emerald
    0xFF0891B2, // Cyan
    0xFF2563EB, // Blue
    0xFF7C3AED, // Violet
    0xFFBE185D, // Pink
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.tag?.name ?? '');
    _direction = widget.tag?.direction ?? TagDirection.increase;
    _colorValue = widget.tag?.colorValue ?? _colorOptions[0];
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.tag == null ? 'タグを追加' : 'タグを編集'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'タグ名'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<TagDirection>(
              value: _direction,
              items: TagDirection.values.map((value) {
                return DropdownMenuItem(value: value, child: Text(tagDirectionLabel(value)));
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _direction = value;
                  });
                }
              },
              decoration: const InputDecoration(labelText: '方向性'),
            ),
            const SizedBox(height: 12),
            const Text('色を選択'),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _colorOptions.map((color) {
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _colorValue = color;
                      });
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: Color(color),
                        shape: BoxShape.circle,
                        border: _colorValue == color
                            ? Border.all(color: Colors.black, width: 3)
                            : null,
                      ),
                      width: 32,
                      height: 32,
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('キャンセル')),
        FilledButton(
          onPressed: () {
            final name = _nameController.text.trim();
            if (name.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('タグ名を入力してください')),
              );
              return;
            }
            final tag = Tag(
              id: widget.tag?.id ?? 0,
              name: name,
              direction: _direction,
              colorValue: _colorValue,
            );
            Navigator.of(context).pop(tag);
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}
