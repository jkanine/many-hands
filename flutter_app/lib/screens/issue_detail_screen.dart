import 'package:flutter/material.dart';

import '../data.dart';
import '../models.dart';
import '../session.dart';
import '../util.dart';
import '../widgets.dart';
import 'issue_form_screen.dart';
import 'task_form_screen.dart';

/// One issue: details, its tasks grouped by state, and the discussion.
class IssueDetailScreen extends StatelessWidget {
  const IssueDetailScreen({super.key, required this.issueId});
  final String issueId;

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    final d = s.data;
    final issue = d.issueById(issueId);
    if (issue == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: EmptyNote('This issue no longer exists.')));
    }
    final tasks = d.tasksFor(issueId);
    final h = issueHealth(tasks);
    final canManage = issue.ownerId == s.user.uid || s.isAdmin;
    final groups = <String, List<Task>>{'Needs someone': [], 'To do': [], 'Doing': [], 'Done': []};
    for (final t in tasks) {
      if (t.assigneeId == null) {
        groups['Needs someone']!.add(t);
      } else {
        groups[taskStatuses[t.status] ?? 'To do']!.add(t);
      }
    }
    for (final l in groups.values) {
      l.sort(bySoonestDue);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Issue'),
        actions: [
          if (canManage)
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'edit') {
                  openScreen(context, IssueFormScreen(issue: issue));
                } else if (v == 'delete') {
                  if (!await confirm(context, 'Delete this issue?', 'This also deletes its ${tasks.length} task${tasks.length == 1 ? '' : 's'}. It can\'t be undone.')) return;
                  if (!context.mounted) return;
                  final ok = await attempt(context, () => Repo.deleteIssue(issue.id, tasks.map((t) => t.id).toList()));
                  if (ok && context.mounted) Navigator.pop(context);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit issue')),
                PopupMenuItem(value: 'delete', child: Text('Delete issue')),
              ],
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-task',
        onPressed: () => openScreen(context, TaskFormScreen(issueId: issueId)),
        icon: const Icon(Icons.add_task),
        label: const Text('Add task'),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
        Text(issue.title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          Pill(issue.statusLabel),
          Pill(h.label, color: healthColor(context, h.label)),
          if (issue.dueDate != null) Pill(dueLabel(issue.dueDate), icon: Icons.event, color: isOverdue(issue.dueDate, issue.status == 'resolved') ? Theme.of(context).colorScheme.error : null),
        ]),
        const SizedBox(height: 8),
        Text('Owner: ${d.nameOf(issue.ownerId)}', style: TextStyle(color: Theme.of(context).colorScheme.outline)),
        if (issue.description.isNotEmpty) ...[const SizedBox(height: 12), Text(issue.description)],
        const SizedBox(height: 8),
        Text(h.sentence, style: const TextStyle(fontWeight: FontWeight.w600)),
        for (final e in groups.entries)
          if (e.value.isNotEmpty) ...[
            SectionTitle(e.key, trailing: Text('${e.value.length}')),
            for (final t in e.value) TaskTile(t, showIssue: false),
          ],
        if (tasks.isEmpty) const EmptyNote('No tasks yet. Add the first one.'),
        const SectionTitle('Discussion'),
        CommentsSection(collection: 'issueComments', parentField: 'issueId', parentId: issueId),
      ]),
    );
  }
}
