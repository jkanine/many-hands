import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../chat_repo.dart';
import '../data.dart';
import '../session.dart';
import '../voice.dart';
import '../widgets.dart';

/// A scrolling list of chat messages with a box to send one (voice works). Shared by rooms and private chats.
class MessageList extends StatefulWidget {
  const MessageList({super.key, required this.stream, required this.onSend, this.onDelete, this.hint = 'Message'});
  final Stream<List<ChatMessage>> stream;
  final Future<void> Function(String text) onSend;
  final Future<void> Function(ChatMessage message)? onDelete;
  final String hint;

  @override
  State<MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<MessageList> {
  final _text = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty || _busy) return;
    setState(() => _busy = true);
    final ok = await attempt(context, () => widget.onSend(t));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Expanded(
        child: StreamBuilder<List<ChatMessage>>(
          stream: widget.stream,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: EmptyNote(friendlyError(snap.error!)));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final list = snap.data!;
            if (list.isEmpty) return const Center(child: EmptyNote('No messages yet. Say hello.'));
            return ListView.builder(
              reverse: true,
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final m = list[i];
                final mine = m.senderId == s.user.uid;
                final canDelete = widget.onDelete != null && (mine || s.isAdmin);
                return Align(
                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: GestureDetector(
                    onLongPress: !canDelete
                        ? null
                        : () async {
                            if (await confirm(context, 'Delete this message?', 'It will be removed for everyone.')) {
                              if (context.mounted) await attempt(context, () => widget.onDelete!(m));
                            }
                          },
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                      decoration: BoxDecoration(
                        color: mine ? scheme.primary : scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (!mine)
                          Text(s.data.nameOf(m.senderId), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: scheme.primary)),
                        Text(m.text, style: TextStyle(color: mine ? scheme.onPrimary : scheme.onSurface)),
                        if (m.createdAt != null)
                          Text(DateFormat.jm().format(m.createdAt!),
                              style: TextStyle(fontSize: 11, color: (mine ? scheme.onPrimary : scheme.onSurface).withAlpha(170))),
                      ]),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: VoiceTextField(controller: _text, label: widget.hint, maxLength: 2000, minLines: 1, maxLines: 4)),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: IconButton.filled(
                onPressed: _busy ? null : _send,
                tooltip: 'Send',
                icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}
