import 'package:flutter/material.dart';

import '../chat_repo.dart';
import '../session.dart';
import '../util.dart';
import '../voice.dart';
import '../widgets.dart';
import 'chat_room_screen.dart';
import 'conversation_screen.dart';

/// Group chat rooms and private messages, in two tabs.
class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Chat'),
          bottom: const TabBar(tabs: [Tab(text: 'Rooms'), Tab(text: 'Messages')]),
        ),
        body: const TabBarView(children: [_RoomsTab(), _MessagesTab()]),
      ),
    );
  }
}

class _RoomsTab extends StatefulWidget {
  const _RoomsTab();

  @override
  State<_RoomsTab> createState() => _RoomsTabState();
}

class _RoomsTabState extends State<_RoomsTab> {
  late final Stream<List<Room>> _rooms = ChatRepo.rooms();

  Future<void> _create() async {
    final name = TextEditingController();
    final desc = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New room'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          VoiceTextField(controller: name, label: 'Room name', hint: 'e.g. Park cleanup crew', maxLength: 60, autofocus: true),
          const SizedBox(height: 12),
          VoiceTextField(controller: desc, label: 'What\'s it for? (optional)', maxLength: 280, minLines: 1, maxLines: 3),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );
    final n = name.text.trim();
    final d = desc.text.trim();
    name.dispose();
    desc.dispose();
    if (result != true || n.isEmpty || !mounted) return;
    final uid = Session.of(context).user.uid;
    await attempt(context, () => ChatRepo.createRoom(uid, n, d));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-room',
        onPressed: _create,
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('New room'),
      ),
      body: StreamBuilder<List<Room>>(
        stream: _rooms,
        builder: (context, snap) {
          final rooms = snap.data ?? const <Room>[];
          return ListView(padding: const EdgeInsets.only(bottom: 96), children: [
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.tag)),
              title: const Text('General'),
              subtitle: const Text('Everyone is here'),
              onTap: () => openScreen(context, const ChatRoomScreen(roomId: ChatRepo.generalRoom, roomName: 'General')),
            ),
            for (final r in rooms)
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.tag)),
                title: Text(r.name),
                subtitle: r.description.isEmpty ? null : Text(r.description, maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => openScreen(context, ChatRoomScreen(roomId: r.id, roomName: r.name, createdBy: r.createdBy)),
              ),
            if (snap.hasError) const EmptyNote('Couldn\'t load rooms.'),
          ]);
        },
      ),
    );
  }
}

class _MessagesTab extends StatelessWidget {
  const _MessagesTab();

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-dm',
        onPressed: () async {
          final others = s.data.members.where((m) => m.id != s.user.uid).toList();
          final picked = await showModalBottomSheet<String>(
            context: context,
            isScrollControlled: true,
            builder: (ctx) => SafeArea(
              child: ListView(shrinkWrap: true, children: [
                const Padding(padding: EdgeInsets.all(16), child: Text('Message who?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                for (final m in others)
                  ListTile(
                    leading: CircleAvatar(child: Text(initials(m.name))),
                    title: Text(m.name),
                    onTap: () => Navigator.pop(ctx, m.id),
                  ),
              ]),
            ),
          );
          if (picked != null && context.mounted) openScreen(context, ConversationScreen(otherId: picked));
        },
        icon: const Icon(Icons.edit_outlined),
        label: const Text('New message'),
      ),
      body: StreamBuilder<List<Conversation>>(
        stream: ChatRepo.conversations(s.user.uid),
        builder: (context, snap) {
          if (snap.hasError) return const Center(child: EmptyNote('Couldn\'t load your messages.'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) return const Center(child: EmptyNote('No private messages yet. Tap "New message" to start one.'));
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final c = list[i];
              final other = c.otherId(s.user.uid);
              final name = s.data.nameOf(other);
              return ListTile(
                leading: CircleAvatar(child: Text(initials(name))),
                title: Text(name),
                subtitle: Text('${c.lastSenderId == s.user.uid ? 'You: ' : ''}${c.lastMessage}', maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => openScreen(context, ConversationScreen(otherId: other)),
              );
            },
          );
        },
      ),
    );
  }
}
