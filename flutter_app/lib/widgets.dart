import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'models.dart';
import 'screens/task_screen.dart';
import 'session.dart';
import 'util.dart';
import 'voice.dart';

void toast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> confirm(BuildContext context, String title, String body, {String action = 'Delete'}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
      ],
    ),
  );
  return result ?? false;
}

/// Runs a database change, shows a friendly message if it fails, and tells the caller whether it worked.
Future<bool> attempt(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } catch (e) {
    if (context.mounted) toast(context, friendlyError(e));
    return false;
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color, this.icon});
  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = color ?? scheme.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color == null ? scheme.secondaryContainer : color!.withAlpha(36),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
        Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fg)),
      ]),
    );
  }
}

Color healthColor(BuildContext context, String label) {
  switch (label) {
    case 'Covered':
      return Colors.green.shade700;
    case 'Thin':
      return Colors.orange.shade800;
    case 'At risk':
      return Theme.of(context).colorScheme.error;
    default:
      return Theme.of(context).colorScheme.outline;
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Row(children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          if (trailing != null) trailing!,
        ]),
      );
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.outline)),
      );
}

/// One task in a list. Opens the task when tapped.
class TaskTile extends StatelessWidget {
  const TaskTile(this.task, {super.key, this.showIssue = true});
  final Task task;
  final bool showIssue;

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    final scheme = Theme.of(context).colorScheme;
    final issue = s.data.issueById(task.issueId);
    final holder = task.assigneeId == null
        ? 'Needs someone'
        : task.assigneeId == s.user.uid
            ? 'You'
            : s.data.nameOf(task.assigneeId);
    final overdue = isOverdue(task.dueDate, task.status == 'done');
    final parts = <String>[
      if (showIssue && issue != null) issue.title,
      holder,
      if (task.dueDate != null) dueLabel(task.dueDate),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: scheme.surfaceContainerHighest.withAlpha(115),
      child: ListTile(
        leading: Icon(
          task.status == 'done'
              ? Icons.check_circle
              : task.status == 'doing'
                  ? Icons.timelapse
                  : task.assigneeId == null
                      ? Icons.person_add_alt
                      : Icons.radio_button_unchecked,
          color: task.status == 'done' ? Colors.green.shade700 : scheme.primary,
        ),
        title: Text(task.title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(parts.join(' · '), style: TextStyle(color: overdue ? scheme.error : null)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openScreen(context, TaskScreen(taskId: task.id)),
      ),
    );
  }
}

/// A due date that can be picked or cleared.
class DateField extends StatelessWidget {
  const DateField({super.key, required this.value, required this.onChanged, this.label = 'Due date (optional)'});
  final String? value;
  final ValueChanged<String?> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      child: Row(children: [
        Expanded(
          child: TextButton.icon(
            style: TextButton.styleFrom(alignment: Alignment.centerLeft),
            icon: const Icon(Icons.event),
            label: Text(value == null ? 'Pick a date' : DateFormat.yMMMd().format(DateTime.parse(value!))),
            onPressed: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: value == null ? now : DateTime.tryParse(value!) ?? now,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (picked != null) onChanged(isoOf(picked));
            },
          ),
        ),
        if (value != null)
          IconButton(icon: const Icon(Icons.clear), tooltip: 'Clear date', onPressed: () => onChanged(null)),
      ]),
    );
  }
}

/// Comments on a task or an issue, with a box to add one (voice works here too).
class CommentsSection extends StatefulWidget {
  const CommentsSection({super.key, required this.collection, required this.parentField, required this.parentId});
  final String collection;
  final String parentField;
  final String parentId;

  @override
  State<CommentsSection> createState() => _CommentsSectionState();
}

class _CommentsSectionState extends State<CommentsSection> {
  final _text = TextEditingController();
  bool _busy = false;
  late final Stream<List<Comment>> _stream = Repo.comments(widget.collection, widget.parentField, widget.parentId);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _busy) return;
    final uid = Session.of(context).user.uid;
    setState(() => _busy = true);
    final ok = await attempt(context, () => Repo.addComment(widget.collection, widget.parentField, widget.parentId, uid, text));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) _text.clear();
  }

  Future<void> _edit(Comment c) async {
    final controller = TextEditingController(text: c.text);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit comment'),
        content: VoiceTextField(controller: controller, label: 'Comment', maxLength: 2000, minLines: 2, maxLines: 5),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (saved == null || saved.isEmpty || saved == c.text || !mounted) return;
    await attempt(context, () => Repo.updateComment(widget.collection, c.id, saved));
  }

  Future<void> _delete(Comment c) async {
    if (!await confirm(context, 'Delete this comment?', 'This can\'t be undone.')) return;
    if (!mounted) return;
    await attempt(context, () => Repo.deleteComment(widget.collection, c.id));
  }

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      StreamBuilder<List<Comment>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return const EmptyNote('Couldn\'t load comments.');
          if (!snap.hasData) return const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) return const EmptyNote('No comments yet.');
          return Column(children: [
            for (final c in list)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.data.nameOf(c.authorId), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text(c.text),
                trailing: c.authorId == s.user.uid
                    ? PopupMenuButton<String>(
                        onSelected: (v) => v == 'edit' ? _edit(c) : _delete(c),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      )
                    : (c.createdAt == null
                        ? null
                        : Text(DateFormat.MMMd().format(c.createdAt!), style: const TextStyle(fontSize: 12))),
              ),
          ]);
        },
      ),
      const SizedBox(height: 8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: VoiceTextField(
            controller: _text,
            label: 'Add a comment',
            maxLength: 2000,
            maxLines: 3,
            minLines: 1,
            textInputAction: TextInputAction.send,
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: IconButton.filled(
            onPressed: _busy ? null : _send,
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send),
            tooltip: 'Post comment',
          ),
        ),
      ]),
    ]);
  }
}
