import 'package:flutter/material.dart';

import '../session.dart';
import '../util.dart';
import '../voice.dart';
import '../widgets.dart';
import 'member_profile_screen.dart';

/// Everyone in the community, with search by name, email or phone (voice works).
class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    final d = s.data;
    final words = _search.text.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final list = d.members.where((m) {
      final text = '${m.name} ${m.email} ${m.phone}'.toLowerCase();
      final digits = phoneDigits(m.phone);
      return words.every((w) {
        if (text.contains(w)) return true;
        final wd = RegExp(r'^[\d()+\-.]+$').hasMatch(w) ? w.replaceAll(RegExp(r'\D'), '') : '';
        return wd.isNotEmpty && digits.contains(wd);
      });
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text('Members (${d.members.length})')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: VoiceTextField(controller: _search, label: 'Search by name, email or phone', onChanged: (_) => setState(() {})),
        ),
        Expanded(
          child: !d.loaded
              ? const Center(child: CircularProgressIndicator())
              : list.isEmpty
                  ? const Center(child: EmptyNote('No members match.'))
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final m = list[i];
                        final open = d.tasks.where((t) => t.assigneeId == m.id && t.status != 'done').length;
                        return ListTile(
                          leading: CircleAvatar(child: Text(initials(m.name))),
                          title: Text(m.id == s.user.uid ? '${m.name} (you)' : m.name),
                          subtitle: Text('$open open task${open == 1 ? '' : 's'}'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => openScreen(context, MemberProfileScreen(memberId: m.id)),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}
