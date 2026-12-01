import 'package:flutter/material.dart';

import '../chat_repo.dart';
import '../session.dart';
import '../widgets.dart';
import 'message_list.dart';

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({super.key, required this.roomId, required this.roomName, this.createdBy});
  final String roomId;
  final String roomName;
  final String? createdBy;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  late final Stream<List<ChatMessage>> _stream = ChatRepo.roomMessages(widget.roomId);

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    final canClose = widget.roomId != ChatRepo.generalRoom && (widget.createdBy == s.user.uid || s.isAdmin);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.roomName),
        actions: [
          if (canClose)
            IconButton(
              tooltip: 'Close room',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (!await confirm(context, 'Close this room?', 'Everyone loses access to it.', action: 'Close room')) return;
                if (!context.mounted) return;
                final ok = await attempt(context, () => ChatRepo.deleteRoom(widget.roomId));
                if (ok && context.mounted) Navigator.pop(context);
              },
            ),
        ],
      ),
      body: MessageList(
        stream: _stream,
        hint: 'Message ${widget.roomName}',
        onSend: (t) => ChatRepo.sendRoomMessage(widget.roomId, s.user.uid, t),
        onDelete: (m) => ChatRepo.deleteRoomMessage(widget.roomId, m.id),
      ),
    );
  }
}
