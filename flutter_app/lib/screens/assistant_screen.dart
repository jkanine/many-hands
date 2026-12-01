import 'dart:convert';

import 'package:flutter/material.dart';

import '../assistant.dart';
import '../data.dart';
import '../session.dart';
import '../voice.dart';
import '../widgets.dart';
import 'task_screen.dart';

String jsonEncodeSafe(Object? v) => jsonEncode(v);

const _suggestions = ['What needs a volunteer?', 'Show my tasks', 'Which issues are at risk?'];

/// Chat with the AI assistant. Ask in your own words (type or speak); it looks things up, and proposes
/// changes that only happen when you tap Confirm.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _history = [];
  final Map<String, AssistantAction> _actions = {};
  String _live = '';
  String _phase = 'idle'; // idle | waiting | streaming
  String _error = '';
  int _run = 0;

  bool get _busy => _phase != 'idle';
  bool get _working => _actions.values.any((a) => a.status == 'working' || a.status == 'undoing');

  @override
  void dispose() {
    _run++;
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Ctx _ctx() {
    final s = Session.of(context);
    final d = s.data;
    return Ctx(s.user.uid, s.member.name, d.members, d.issues, d.tasks);
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    });
  }

  /// Puts a tool result straight after its call (and any results already there), so calls and results stay paired.
  void _withResult(String callId, Map<String, dynamic> result) {
    if (_history.any((m) => m['role'] == 'tool' && m['tool_call_id'] == callId)) return;
    final at = _history.indexWhere((m) => m['role'] == 'assistant' && (m['tool_calls'] as List?)?.any((c) => (c as Map)['id'] == callId) == true);
    if (at < 0) return;
    var end = at + 1;
    while (end < _history.length && _history[end]['role'] == 'tool') {
      end++;
    }
    _history.insert(end, {'role': 'tool', 'tool_call_id': callId, 'content': jsonEncodeSafe(result)});
  }

  Future<void> _converse() async {
    final run = ++_run;
    setState(() {
      _error = '';
      _phase = 'waiting';
    });
    try {
      for (var round = 0; round < maxRounds; round++) {
        if (run != _run || !mounted) return;
        final system = buildSystemPrompt(_ctx());
        final result = await streamChat(
          requestMessages(system, _history),
          cancelled: () => run != _run,
          onText: (t) {
            if (run != _run || !mounted) return;
            setState(() {
              _phase = 'streaming';
              _live = t;
            });
            _toEnd();
          },
        );
        if (run != _run || !mounted) return;
        setState(() => _live = '');
        final reply = <String, dynamic>{'role': 'assistant', 'content': result.content};
        if (result.toolCalls.isNotEmpty) {
          reply['tool_calls'] = [
            for (final c in result.toolCalls) {'id': c.id, 'type': 'function', 'function': {'name': c.name, 'arguments': c.arguments.isEmpty ? '{}' : c.arguments}},
          ];
        } else if (result.content.trim().isEmpty) {
          reply['content'] = 'I don\'t have an answer for that.';
        }
        _history.add(reply);
        if (result.toolCalls.isEmpty) break;

        final ctx = _ctx();
        var lookedUp = false;
        var awaiting = false;
        for (final call in result.toolCalls) {
          if (readTools.contains(call.name)) {
            _withResult(call.id, findTasks(parseArgs(call.arguments) ?? {}, ctx));
            lookedUp = true;
          } else if (writeTools.contains(call.name)) {
            final plan = planAction(call.id, call.name, call.arguments, ctx);
            _actions[call.id] = plan;
            if (plan.status == 'refused') {
              _withResult(call.id, {'ok': false, 'refused': plan.reason});
            } else {
              awaiting = true;
            }
          } else {
            _withResult(call.id, {'ok': false, 'error': 'Unknown tool.'});
          }
        }
        if (mounted) setState(() {});
        // Stop at a Confirm card; carry on only when a lookup needs an answer written around it.
        if (awaiting || !lookedUp) break;
        if (mounted) setState(() => _phase = 'waiting');
      }
    } catch (e) {
      if (run == _run && mounted) {
        final message = chatErrorText(e);
        setState(() => _error = message);
      }
    } finally {
      if (run == _run && mounted) {
        setState(() {
          _live = '';
          _phase = 'idle';
        });
        _toEnd();
      }
    }
  }

  void _send(String raw) {
    final content = raw.trim();
    if (content.isEmpty || _busy || _working) return;
    // A new message moves on from any change still waiting for Confirm, so it counts as cancelled.
    for (final e in _actions.entries) {
      if (e.value.status == 'pending') {
        e.value.status = 'cancelled';
        _withResult(e.key, {'ok': false, 'cancelled': true});
      }
    }
    _history.add({'role': 'user', 'content': content});
    _text.clear();
    setState(() {});
    _toEnd();
    _converse();
  }

  Future<void> _confirm(AssistantAction a) async {
    if (a.status != 'pending') return;
    setState(() => a.status = 'working');
    try {
      await runAction(a, _ctx());
      a.status = 'done';
      a.error = '';
      _withResult(a.callId, {'ok': true, 'result': a.doneText});
    } catch (e) {
      a.status = 'failed';
      a.error = friendlyError(e);
      _withResult(a.callId, {'ok': false, 'error': a.error});
    }
    if (mounted) setState(() {});
  }

  void _cancel(AssistantAction a) {
    setState(() => a.status = 'cancelled');
    _withResult(a.callId, {'ok': false, 'cancelled': true});
  }

  Future<void> _undo(AssistantAction a) async {
    setState(() {
      a.status = 'undoing';
      a.error = '';
    });
    try {
      await undoAction(a);
      a.status = 'undone';
      _history.add({'role': 'user', 'hidden': true, 'content': '[Note: I pressed Undo on "${a.summary}". That change has been reversed.]'});
    } catch (e) {
      a.status = 'done';
      a.error = friendlyError(e);
    }
    if (mounted) setState(() {});
  }

  void _newChat() {
    if (_working) return;
    _run++;
    setState(() {
      _history = [];
      _actions.clear();
      _live = '';
      _error = '';
      _phase = 'idle';
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = _history.where((m) => m['role'] != 'tool' && m['hidden'] != true).toList();
    final empty = shown.isEmpty && !_busy && _error.isEmpty;
    final last = _history.isEmpty ? null : _history.last;
    final canRetry = last != null && (last['role'] == 'user' || last['role'] == 'tool');
    final first = Session.of(context).member.name.trim().split(RegExp(r'\s+')).first;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assistant'),
        actions: [TextButton(onPressed: shown.isEmpty || _working ? null : _newChat, child: const Text('New chat'))],
      ),
      body: Column(children: [
        Expanded(
          child: ListView(controller: _scroll, padding: const EdgeInsets.all(16), children: [
            if (empty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(children: [
                  Icon(Icons.auto_awesome, size: 48, color: scheme.primary),
                  const SizedBox(height: 12),
                  Text('Hi, $first.', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  const Text(
                    'Ask what needs a volunteer, search for tasks, take a task, update yours, or leave a comment. You\'ll confirm every change. Tap the mic to talk.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                    for (final s in _suggestions) ActionChip(label: Text(s), onPressed: () => _send(s)),
                  ]),
                ]),
              ),
            for (final m in shown) ..._turn(m, scheme),
            if (_live.isNotEmpty) _bubble(_live, false, scheme),
            if (_phase == 'waiting') const Padding(padding: EdgeInsets.all(12), child: Align(alignment: Alignment.centerLeft, child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)))),
            if (_error.isNotEmpty)
              Card(
                color: scheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Expanded(child: Text(_error, style: TextStyle(color: scheme.onErrorContainer))),
                    if (canRetry) TextButton(onPressed: _busy ? null : _converse, child: const Text('Try again')),
                  ]),
                ),
              ),
          ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: VoiceTextField(
                  controller: _text,
                  label: 'Ask about tasks, or ask me to do something',
                  maxLength: 4000,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _send,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: _busy
                    ? IconButton.filledTonal(onPressed: () => setState(() {
                          _run++;
                          if (_live.trim().isNotEmpty) _history.add({'role': 'assistant', 'content': _live});
                          _live = '';
                          _phase = 'idle';
                        }), icon: const Icon(Icons.stop), tooltip: 'Stop')
                    : IconButton.filled(onPressed: _working ? null : () => _send(_text.text), icon: const Icon(Icons.arrow_upward), tooltip: 'Send'),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _bubble(String text, bool mine, ColorScheme scheme) => Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.85),
          decoration: BoxDecoration(color: mine ? scheme.primary : scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)),
          child: SelectableText(text, style: TextStyle(color: mine ? scheme.onPrimary : scheme.onSurface)),
        ),
      );

  List<Widget> _turn(Map<String, dynamic> m, ColorScheme scheme) {
    if (m['role'] == 'user') return [_bubble('${m['content']}', true, scheme)];
    final out = <Widget>[];
    final content = '${m['content'] ?? ''}';
    if (content.trim().isNotEmpty) out.add(_bubble(content, false, scheme));
    for (final c in (m['tool_calls'] as List? ?? const [])) {
      final a = _actions[(c as Map)['id']];
      if (a != null) out.add(_card(a, scheme));
    }
    return out;
  }

  Widget _card(AssistantAction a, ColorScheme scheme) {
    Widget wrap(Color bg, Color fg, List<Widget> children) => Card(
          color: bg,
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: Padding(padding: const EdgeInsets.all(14), child: DefaultTextStyle.merge(style: TextStyle(color: fg), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children))),
        );
    switch (a.status) {
      case 'refused':
        return wrap(scheme.tertiaryContainer, scheme.onTertiaryContainer, [
          const Text('I can\'t do that.', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(a.reason),
          if (a.altLabel != null)
            TextButton(onPressed: () => setState(() => _text.text = a.altDraft ?? ''), child: Text(a.altLabel!)),
        ]);
      case 'pending':
      case 'working':
        final working = a.status == 'working';
        return wrap(scheme.secondaryContainer, scheme.onSecondaryContainer, [
          Text(a.summary, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(a.detail),
          const SizedBox(height: 8),
          Row(children: [
            FilledButton(onPressed: working ? null : () => _confirm(a), child: Text(working ? 'Working…' : 'Confirm')),
            const SizedBox(width: 8),
            TextButton(onPressed: working ? null : () => _cancel(a), child: const Text('Cancel')),
          ]),
        ]);
      case 'done':
      case 'undoing':
        return wrap(Colors.green.withAlpha(40), scheme.onSurface, [
          Text('Done. ${a.doneText}', style: const TextStyle(fontWeight: FontWeight.w600)),
          Row(children: [
            TextButton(onPressed: a.status == 'undoing' ? null : () => _undo(a), child: Text(a.status == 'undoing' ? 'Undoing…' : 'Undo')),
            if (a.taskId != null)
              TextButton(onPressed: () => openScreen(context, TaskScreen(taskId: a.taskId!)), child: const Text('Open task')),
          ]),
          if (a.error.isNotEmpty) Text(a.error, style: TextStyle(color: scheme.error)),
        ]);
      case 'failed':
        return wrap(scheme.errorContainer, scheme.onErrorContainer, [const Text('That didn\'t work.', style: TextStyle(fontWeight: FontWeight.w700)), Text(a.error)]);
      case 'undone':
        return wrap(scheme.surfaceContainerHighest, scheme.onSurface, [Text('Undone: ${a.summary.replaceAll('?', '')}')]);
      default:
        return wrap(scheme.surfaceContainerHighest, scheme.outline, [const Text('Cancelled.')]);
    }
  }
}
