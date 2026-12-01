import 'package:flutter/material.dart';

import '../models.dart';
import '../session.dart';
import '../util.dart';
import '../voice.dart';
import '../widgets.dart';
import 'issue_detail_screen.dart';
import 'issue_form_screen.dart';

/// All issues, with a search box (voice works) and Active / Resolved / All views.
class IssuesScreen extends StatefulWidget {
  const IssuesScreen({super.key});

  @override
  State<IssuesScreen> createState() => _IssuesScreenState();
}

class _IssuesScreenState extends State<IssuesScreen> {
  final _search = TextEditingController();
  String _view = 'active';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = Session.of(context).data;
    final words = _search.text.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final list = d.issues.where((i) {
      if (_view == 'active' && i.status == 'resolved') return false;
      if (_view == 'resolved' && i.status != 'resolved') return false;
      final text = '${i.title} ${i.description}'.toLowerCase();
      return words.every(text.contains);
    }).toList()
      ..sort((a, b) {
        if (a.dueDate == b.dueDate) return a.title.compareTo(b.title);
        if (a.dueDate == null) return 1;
        if (b.dueDate == null) return -1;
        return a.dueDate!.compareTo(b.dueDate!);
      });

    return Scaffold(
      appBar: AppBar(title: const Text('Issues')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-issue',
        onPressed: () => openScreen(context, const IssueFormScreen()),
        icon: const Icon(Icons.add),
        label: const Text('New issue'),
      ),
      body: !d.loaded
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: VoiceTextField(controller: _search, label: 'Search issues', onChanged: (_) => setState(() {})),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Wrap(spacing: 8, children: [
                  for (final e in {'active': 'Active', 'resolved': 'Resolved', 'all': 'All'}.entries)
                    ChoiceChip(label: Text(e.value), selected: _view == e.key, onSelected: (_) => setState(() => _view = e.key)),
                ]),
              ),
              Expanded(
                child: list.isEmpty
                    ? const Center(child: EmptyNote('No issues match.'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                        itemCount: list.length,
                        itemBuilder: (context, i) {
                          final issue = list[i];
                          final h = issueHealth(d.tasksFor(issue.id));
                          return Card(
                            elevation: 0,
                            margin: const EdgeInsets.only(bottom: 8),
                            color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(115),
                            child: ListTile(
                              title: Text(issue.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text([
                                issue.statusLabel,
                                '${h.assigned} of ${h.total} tasks have someone',
                                if (issue.dueDate != null) dueLabel(issue.dueDate),
                              ].join(' · ')),
                              trailing: Pill(h.label, color: healthColor(context, h.label)),
                              onTap: () => openScreen(context, IssueDetailScreen(issueId: issue.id)),
                            ),
                          );
                        },
                      ),
              ),
            ]),
    );
  }
}
