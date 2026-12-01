import 'package:flutter/material.dart';

import '../data.dart';
import '../models.dart';
import '../session.dart';
import '../voice.dart';
import '../widgets.dart';

/// Add a task to an issue, or edit one you hold (pass [task]).
class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({super.key, required this.issueId, this.task});
  final String issueId;
  final Task? task;

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.task?.title ?? '');
  late final _desc = TextEditingController(text: widget.task?.description ?? '');
  late String _status = widget.task?.status ?? 'todo';
  late String? _due = widget.task?.dueDate;
  bool _mine = false;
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
      if (widget.task == null) {
        await Repo.createTask(
          uid,
          issueId: widget.issueId,
          title: title,
          description: desc,
          status: _mine ? _status : 'todo',
          assigneeId: _mine ? uid : null,
          dueDate: _due,
        );
      } else {
        await Repo.updateTask(widget.task!.id, {'title': title, 'description': desc, 'status': _status, 'dueDate': _due});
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
    final editing = widget.task != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit task' : 'Add a task')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          VoiceTextField(
            controller: _title,
            label: 'What needs doing?',
            maxLength: 120,
            validator: (v) => (v ?? '').trim().isEmpty ? 'Give the task a title.' : null,
          ),
          const SizedBox(height: 12),
          VoiceTextField(controller: _desc, label: 'Details (optional)', maxLength: 2000, minLines: 3, maxLines: 6),
          const SizedBox(height: 12),
          DateField(value: _due, onChanged: (v) => setState(() => _due = v)),
          if (!editing) ...[
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('I\'ll do this one'),
              subtitle: const Text('Leave off to let a volunteer take it.'),
              value: _mine,
              onChanged: (v) => setState(() => _mine = v),
            ),
          ],
          if (editing || _mine) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
              items: [for (final e in taskStatuses.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) => setState(() => _status = v ?? _status),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Padding(padding: const EdgeInsets.all(12), child: Text(editing ? 'Save changes' : 'Add task')),
          ),
        ]),
      ),
    );
  }
}
