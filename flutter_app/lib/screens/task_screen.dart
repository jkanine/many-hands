import 'package:flutter/material.dart';

import '../data.dart';
import '../models.dart';
import '../session.dart';
import '../util.dart';
import '../widgets.dart';
import 'issue_detail_screen.dart';
import 'task_form_screen.dart';

/// One task: take it, change its status, give it back, reassign it (issue owner), comment, edit or delete.
class TaskScreen extends StatefulWidget {
  const TaskScreen({super.key, required this.taskId});
  final String taskId;

  @override
  State<TaskScreen> createState() => _TaskScreenState();
}

class _TaskScreenState extends State<TaskScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    setState(() => _busy = true);
    final ok = await attempt(context, action);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok && done != null) toast(context, done);
  }

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    final d = s.data;
    final task = d.taskById(widget.taskId);
    if (task == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: EmptyNote('This task no longer exists.')));
    }
    final issue = d.issueById(task.issueId);
    final mine = task.assigneeId == s.user.uid;
    final isOwner = issue?.ownerId == s.user.uid;
    final canDelete = mine || isOwner || s.isAdmin;
    final overdue = isOverdue(task.dueDate, task.status == 'done');
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task'),
        actions: [
          if (mine || canDelete)
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'edit') {
                  openScreen(context, TaskFormScreen(issueId: task.issueId, task: task));
                } else if (v == 'delete') {
                  if (!await confirm(context, 'Delete this task?', 'This can\'t be undone.')) return;
                  if (!context.mounted) return;
                  final ok = await attempt(context, () => Repo.deleteTask(task.id));
                  if (ok && context.mounted) Navigator.pop(context);
                }
              },
              itemBuilder: (_) => [
                if (mine) const PopupMenuItem(value: 'edit', child: Text('Edit task')),
                if (canDelete) const PopupMenuItem(value: 'delete', child: Text('Delete task')),
              ],
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(task.title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          Pill(task.assigneeId == null ? 'Needs someone' : task.statusLabel,
              color: task.assigneeId == null ? scheme.error : null),
          if (task.dueDate != null) Pill(dueLabel(task.dueDate), icon: Icons.event, color: overdue ? scheme.error : null),
        ]),
        const SizedBox(height: 12),
        if (issue != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.flag_outlined),
            title: Text(issue.title),
            subtitle: const Text('Part of this issue'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openScreen(context, IssueDetailScreen(issueId: issue.id)),
          ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.person_outline),
          title: Text(task.assigneeId == null ? 'Nobody yet' : mine ? 'You' : d.nameOf(task.assigneeId)),
          subtitle: const Text('Held by'),
        ),
        if (task.description.isNotEmpty) ...[const SizedBox(height: 4), Text(task.description)],
        const SizedBox(height: 16),
        if (task.assigneeId == null)
          FilledButton.icon(
            onPressed: _busy ? null : () => _run(() => Repo.takeTask(task.id, s.user.uid), done: 'You took this task.'),
            icon: const Icon(Icons.pan_tool_alt_outlined),
            label: const Padding(padding: EdgeInsets.all(10), child: Text('I\'ll take this')),
          ),
        if (mine) ...[
          Text('Status', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: [for (final e in taskStatuses.entries) ButtonSegment(value: e.key, label: Text(e.value))],
            selected: {task.status},
            onSelectionChanged: _busy ? null : (v) => _run(() => Repo.updateTask(task.id, {'status': v.first})),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _busy
                ? null
                : () => _run(() => Repo.updateTask(task.id, {'assigneeId': null, 'status': 'todo'}), done: 'Given back. Someone else can take it.'),
            icon: const Icon(Icons.undo),
            label: const Text('Give it back'),
          ),
        ],
        if (isOwner && task.assigneeId != s.user.uid) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            initialValue: task.assigneeId,
            decoration: const InputDecoration(labelText: 'Assign to (issue owner)', border: OutlineInputBorder()),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Nobody')),
              for (final m in d.members) DropdownMenuItem<String?>(value: m.id, child: Text(m.name)),
            ],
            onChanged: _busy
                ? null
                : (v) => _run(() => Repo.updateTask(task.id, {'assigneeId': v, if (v == null) 'status': 'todo'})),
          ),
        ],
        if (!mine && task.assigneeId != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Only ${d.nameOf(task.assigneeId)} can change this task. You can leave a comment below.',
                style: TextStyle(color: scheme.outline)),
          ),
        const SectionTitle('Comments'),
        CommentsSection(collection: 'comments', parentField: 'taskId', parentId: task.id),
        const SizedBox(height: 32),
      ]),
    );
  }
}
