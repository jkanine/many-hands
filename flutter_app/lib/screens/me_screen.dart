import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data.dart';
import '../session.dart';
import '../util.dart';
import '../widgets.dart';
import 'admin_screen.dart';
import 'calendar_screen.dart';

class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    final m = s.member;
    final mine = s.data.tasks.where((t) => t.assigneeId == m.id && s.data.issueById(t.issueId) != null).toList();
    final done = mine.where((t) => t.status == 'done').length;
    return Scaffold(
      appBar: AppBar(title: const Text('Me')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(child: CircleAvatar(radius: 36, child: Text(initials(m.name), style: const TextStyle(fontSize: 24)))),
        const SizedBox(height: 12),
        Center(child: Text(m.name, style: Theme.of(context).textTheme.headlineSmall)),
        if (s.isAdmin) const Center(child: Padding(padding: EdgeInsets.only(top: 4), child: Pill('Admin', icon: Icons.shield_outlined))),
        const SizedBox(height: 12),
        ListTile(leading: const Icon(Icons.email_outlined), title: Text(m.email)),
        ListTile(leading: const Icon(Icons.phone_outlined), title: Text(m.phone)),
        ListTile(leading: const Icon(Icons.task_alt), title: Text('$done of ${mine.length} of your tasks done')),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.edit_outlined),
          title: const Text('Edit profile'),
          onTap: () => openScreen(context, const EditProfileScreen()),
        ),
        ListTile(
          leading: const Icon(Icons.calendar_month_outlined),
          title: const Text('Calendar'),
          onTap: () => openScreen(context, const CalendarScreen()),
        ),
        if (s.isAdmin)
          ListTile(
            leading: const Icon(Icons.shield_outlined),
            title: const Text('Admin'),
            onTap: () => openScreen(context, const AdminScreen()),
          ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Log out'),
          onTap: () async {
            if (await confirm(context, 'Log out?', 'You can log back in any time.', action: 'Log out')) {
              await FirebaseAuth.instance.signOut();
            }
          },
        ),
      ]),
    );
  }
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  TextEditingController? _name;
  TextEditingController? _phone;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final m = Session.of(context).member;
    _name ??= TextEditingController(text: m.name);
    _phone ??= TextEditingController(text: m.phone);
  }

  @override
  void dispose() {
    _name?.dispose();
    _phone?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final uid = Session.of(context).user.uid;
    setState(() => _busy = true);
    final ok = await attempt(context, () => Repo.updateMember(uid, {'name': _name!.text.trim(), 'phone': formatPhone(_phone!.text)}));
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _name,
            maxLength: 80,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Full name', counterText: '', border: OutlineInputBorder()),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name.' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone', hintText: '(555) 123-4567', border: OutlineInputBorder()),
            onChanged: (v) {
              final f = formatPhone(v);
              if (f != v) _phone!.value = TextEditingValue(text: f, selection: TextSelection.collapsed(offset: f.length));
            },
            validator: (v) => phoneDigits(v ?? '').length == 10 ? null : 'Enter a 10-digit phone number.',
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _busy ? null : _save, child: const Padding(padding: EdgeInsets.all(12), child: Text('Save'))),
        ]),
      ),
    );
  }
}
