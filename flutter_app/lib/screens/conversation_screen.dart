import 'package:flutter/material.dart';

import '../chat_repo.dart';
import '../session.dart';
import 'message_list.dart';

/// A private chat with one other member.
class ConversationScreen extends StatelessWidget {
  const ConversationScreen({super.key, required this.otherId});
  final String otherId;

  @override
  Widget build(BuildContext context) {
    final s = Session.of(context);
    final name = s.data.nameOf(otherId);
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: MessageList(
        stream: ChatRepo.directMessages(conversationIdFor(s.user.uid, otherId)),
        hint: 'Message $name',
        onSend: (t) => ChatRepo.sendDirect(s.user.uid, otherId, t),
      ),
    );
  }
}
