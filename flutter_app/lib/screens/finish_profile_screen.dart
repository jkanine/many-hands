import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data.dart';
import '../util.dart';
import '../widgets.dart';

/// Shown when someone has a login but no saved profile yet.
class FinishProfileScreen extends StatefulWidget {
  const FinishProfileScreen({super.key, required this.user});
  final User user;

  @override
  State<FinishProfileScreen> createState() => _FinishProfileScreenState();
}

class _FinishProfileScreenState extends State<FinishProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final ok = await attempt(
      context,
      () => Repo.saveNewMember(
        widget.user.uid,
        name: _name.text.trim(),
        email: widget.user.email ?? '',
        phone: formatPhone(_phone.text),
      ),
    );
    if (mounted && !ok) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Finish your profile'),
        actions: [TextButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Log out'))],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(24), children: [
          const Text('Tell the group who you are so people can reach you.'),
          const SizedBox(height: 16),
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
              if (f != v) _phone.value = TextEditingValue(text: f, selection: TextSelection.collapsed(offset: f.length));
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
