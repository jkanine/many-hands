import 'package:flutter/material.dart';

import '../data.dart';
import '../models.dart';
import '../session.dart';
import '../voice.dart';
import '../widgets.dart';

/// Create an issue, or edit one (pass [issue]).
class IssueFormScreen extends StatefulWidget {
  const IssueFormScreen({super.key, this.issue});
  final Issue? issue;

  @override
  State<IssueFormScreen> createState() => _IssueFormScreenState();
}

class _IssueFormScreenState extends State<IssueFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.issue?.title ?? '');
  late final _desc = TextEditingController(text: widget.issue?.description ?? '');
  late String _status = widget.issue?.status ?? 'open';
  late String? _due = widget.issue?.dueDate;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final uid = Session.of(context).user.uid;
    setState(() => _busy = true);
    final title = _title.text.trim();
    final desc = _desc.text.trim();
    final ok = await attempt(context, () async {
      if (widget.issue == null) {
        await Repo.createIssue(uid, title: title, description: desc, status: _status, dueDate: _due);
      } else {
        await Repo.updateIssue(widget.issue!.id, {'title': title, 'description': desc, 'status': _status, 'dueDate': _due});
      }
    });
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
      appBar: AppBar(title: Text(widget.issue == null ? 'New issue' : 'Edit issue')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          VoiceTextField(
            controller: _title,
            label: 'Title',
            hint: 'e.g. Spring coat drive',
            maxLength: 120,
            validator: (v) => (v ?? '').trim().isEmpty ? 'Give the issue a title.' : null,
          ),
          const SizedBox(height: 12),
          VoiceTextField(controller: _desc, label: 'Description', hint: 'What\'s this about? Where?', maxLength: 2000, minLines: 3, maxLines: 6),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
            items: [for (final e in issueStatuses.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _status = v ?? _status),
          ),
          const SizedBox(height: 12),
          DateField(value: _due, onChanged: (v) => setState(() => _due = v)),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Padding(padding: const EdgeInsets.all(12), child: Text(widget.issue == null ? 'Create issue' : 'Save changes')),
          ),
        ]),
      ),
    );
  }
}
