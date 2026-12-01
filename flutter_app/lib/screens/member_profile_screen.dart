import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../session.dart';
import '../util.dart';
import '../widgets.dart';
import 'conversation_screen.dart';

class MemberProfileScreen extends StatelessWidget {
  const MemberProfileScreen({super.key, required this.memberId});
  final String memberId;

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    final d = s.data;
    final m = d.memberById(memberId);
    if (m == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: EmptyNote('This member is no longer in the community.')));
    }
    final tasks = d.tasks.where((t) => t.assigneeId == m.id && d.issueById(t.issueId) != null).toList()
      ..sort((a, b) => (a.status == 'done' ? 1 : 0).compareTo(b.status == 'done' ? 1 : 0));
    void copy(String label, String value) {
      Clipboard.setData(ClipboardData(text: value));
      toast(context, '$label copied.');
    }

    return Scaffold(
      appBar: AppBar(title: Text(m.name)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(child: CircleAvatar(radius: 36, child: Text(initials(m.name), style: const TextStyle(fontSize: 24)))),
        const SizedBox(height: 12),
        Center(child: Text(m.name, style: Theme.of(context).textTheme.headlineSmall)),
        if (m.createdAt != null)
          Center(child: Text('Joined ${DateFormat.yMMMd().format(m.createdAt!)}', style: TextStyle(color: Theme.of(context).colorScheme.outline))),
        const SizedBox(height: 16),
        ListTile(
          leading: const Icon(Icons.email_outlined),
          title: Text(m.email),
          subtitle: const Text('Tap to copy'),
          onTap: () => copy('Email', m.email),
        ),
        ListTile(
          leading: const Icon(Icons.phone_outlined),
          title: Text(m.phone),
          subtitle: const Text('Tap to copy'),
          onTap: () => copy('Phone', m.phone),
        ),
        if (m.id != s.user.uid)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: FilledButton.icon(
              onPressed: () => openScreen(context, ConversationScreen(otherId: m.id)),
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Padding(padding: EdgeInsets.all(10), child: Text('Send a message')),
            ),
          ),
        SectionTitle('Tasks', trailing: Text('${tasks.length}')),
        if (tasks.isEmpty) const EmptyNote('No tasks yet.'),
        for (final t in tasks) TaskTile(t),
      ]),
    );
  }
}
