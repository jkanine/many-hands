import 'package:flutter/material.dart';

import '../chat_repo.dart';
import '../session.dart';
import '../widgets.dart';

/// Remove members and let removed members back in. Only admins see this.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    final d = s.data;
    return Scaffold(
      appBar: AppBar(title: const Text('Admin')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const SectionTitle('Members'),
        for (final m in d.members)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(m.name),
            subtitle: Text(m.email),
            trailing: m.id == s.user.uid
                ? const Text('You')
                : TextButton(
                    onPressed: () async {
                      final held = d.tasks.where((t) => t.assigneeId == m.id).map((t) => t.id).toList();
                      if (!await confirm(context, 'Remove ${m.name}?', 'They lose access and their ${held.length} task${held.length == 1 ? '' : 's'} go back to "Needs someone". You can let them back in later.', action: 'Remove')) return;
                      if (!context.mounted) return;
                      final ok = await attempt(context, () => AdminRepo.kick(s.user.uid, m.id, held));
                      if (ok && context.mounted) toast(context, '${m.name} was removed.');
                    },
                    child: const Text('Remove'),
                  ),
          ),
        const SectionTitle('Removed members'),
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: AdminRepo.bans(),
          builder: (context, snap) {
            if (snap.hasError) return const EmptyNote('Couldn\'t load removed members.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final bans = snap.data!;
            if (bans.isEmpty) return const EmptyNote('Nobody has been removed.');
            return Column(children: [
              for (final b in bans)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${b['name'] ?? 'Unknown'}'),
                  subtitle: Text('${b['email'] ?? ''}'),
                  trailing: TextButton(
                    onPressed: () async {
                      final ok = await attempt(context, () => AdminRepo.unban(b['id'] as String));
                      if (ok && context.mounted) toast(context, 'Let back in.');
                    },
                    child: const Text('Let back in'),
                  ),
                ),
            ]);
          },
        ),
      ]),
    );
  }
}
