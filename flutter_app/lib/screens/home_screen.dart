import 'package:flutter/material.dart';

import '../models.dart';
import '../session.dart';
import '../widgets.dart';
import 'calendar_screen.dart';
import 'issue_detail_screen.dart';

/// What needs a volunteer, what is yours, and which issues are at risk.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    final d = s.data;
    if (!d.loaded) return const Center(child: CircularProgressIndicator());

    final live = d.tasks.where((t) => d.issueById(t.issueId) != null).toList();
    final needs = live.where((t) => t.assigneeId == null && t.status != 'done').toList()..sort(bySoonestDue);
    final mine = live.where((t) => t.assigneeId == s.user.uid && t.status != 'done').toList()..sort(bySoonestDue);
    final atRisk = d.issues.where((i) => i.status != 'resolved').map((i) => MapEntry(i, issueHealth(d.tasksFor(i.id)))).where((e) => e.value.label == 'At risk' || e.value.label == 'Orphaned').toList();
    final first = s.member.name.trim().split(RegExp(r'\s+')).first;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Many Hands'),
        actions: [
          IconButton(
            tooltip: 'Calendar',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => openScreen(context, const CalendarScreen()),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
        Text('Hi, $first.', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          needs.isEmpty ? 'Every open task has someone. Nice work.' : '${needs.length} task${needs.length == 1 ? '' : 's'} still need a volunteer.',
          style: TextStyle(color: Theme.of(context).colorScheme.outline),
        ),
        SectionTitle('Needs a volunteer', trailing: Text('${needs.length}')),
        if (needs.isEmpty) const EmptyNote('Nothing is waiting for someone.'),
        for (final t in needs.take(8)) TaskTile(t),
        if (needs.length > 8) EmptyNote('and ${needs.length - 8} more. Open an issue to see them.'),
        SectionTitle('Your tasks', trailing: Text('${mine.length}')),
        if (mine.isEmpty) const EmptyNote('You don\'t have any open tasks. Take one above.'),
        for (final t in mine) TaskTile(t),
        SectionTitle('Issues at risk', trailing: Text('${atRisk.length}')),
        if (atRisk.isEmpty) const EmptyNote('No issues are at risk.'),
        for (final e in atRisk.take(8))
          Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 8),
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(115),
            child: ListTile(
              title: Text(e.key.title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(e.value.sentence),
              trailing: Pill(e.value.label, color: healthColor(context, e.value.label)),
              onTap: () => openScreen(context, IssueDetailScreen(issueId: e.key.id)),
            ),
          ),
      ]),
    );
  }
}
