import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../session.dart';
import '../util.dart';
import '../widgets.dart';
import 'issue_detail_screen.dart';

/// Everything with a due date, one month at a time, grouped by day.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final d = Session.of(context).data;
    final key = DateFormat('yyyy-MM').format(_month);
    final days = <String, List<Widget>>{};
    void add(String? iso, Widget w) {
      if (iso == null || !iso.startsWith(key)) return;
      days.putIfAbsent(iso, () => []).add(w);
    }

    for (final i in d.issues) {
      add(
        i.dueDate,
        Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: Text(i.title),
            subtitle: Text('Issue · ${i.statusLabel}'),
            onTap: () => openScreen(context, IssueDetailScreen(issueId: i.id)),
          ),
        ),
      );
    }
    for (final t in d.tasks) {
      if (d.issueById(t.issueId) == null) continue;
      add(t.dueDate, TaskTile(t));
    }
    final sorted = days.keys.toList()..sort();

    return Scaffold(
      appBar: AppBar(title: const Text('Calendar')),
      body: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(
            tooltip: 'Previous month',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
          ),
          Text(DateFormat.yMMMM().format(_month), style: Theme.of(context).textTheme.titleMedium),
          IconButton(
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
          ),
        ]),
        Expanded(
          child: sorted.isEmpty
              ? const Center(child: EmptyNote('Nothing is due this month.'))
              : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
                  for (final iso in sorted) ...[
                    SectionTitle('${DateFormat.MMMEd().format(DateTime.parse(iso))}${iso == todayIso() ? ' (today)' : ''}'),
                    ...days[iso]!,
                  ],
                ]),
        ),
      ]),
    );
  }
}
