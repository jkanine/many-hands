import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'data.dart';

FirebaseFirestore get _db => FirebaseFirestore.instance;

DateTime? _t(Object? v) => v is Timestamp ? v.toDate() : null;

class ChatMessage {
  ChatMessage(this.id, this.senderId, this.text, this.createdAt);
  final String id;
  final String senderId;
  final String text;
  final DateTime? createdAt;

  factory ChatMessage.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    return ChatMessage(d.id, m['senderId'] is String ? m['senderId'] as String : '', m['text'] is String ? m['text'] as String : '', _t(m['createdAt']));
  }
}

class Room {
  Room(this.id, this.name, this.description, this.createdBy);
  final String id;
  final String name;
  final String description;
  final String createdBy;
}

class Conversation {
  Conversation(this.id, this.participants, this.lastMessage, this.lastSenderId, this.updatedAt);
  final String id;
  final List<String> participants;
  final String lastMessage;
  final String? lastSenderId;
  final DateTime? updatedAt;
  String otherId(String me) => participants.firstWhere((p) => p != me, orElse: () => me);
}

/// Same id the website uses, so both apps share conversations.
String conversationIdFor(String a, String b) {
  if (a.trim().isEmpty || b.trim().isEmpty || a == b) throw AppError('A conversation needs two different members.');
  final ids = [a, b]..sort();
  return ids.map((u) => Uri.encodeComponent(u).replaceAll('~', '%7E')).join('~');
}

class ChatRepo {
  static const generalRoom = 'general';

  static Stream<List<Room>> rooms() => _db.collection('chatRooms').snapshots().map((s) {
        final list = s.docs.map((d) {
          final m = d.data();
          return Room(d.id, '${m['name'] ?? ''}', '${m['description'] ?? ''}', '${m['createdBy'] ?? ''}');
        }).toList();
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return list;
      });

  static Future<void> createRoom(String uid, String name, String description) =>
      _db.collection('chatRooms').add({'name': name, 'description': description, 'createdBy': uid, 'createdAt': FieldValue.serverTimestamp()});

  static Future<void> deleteRoom(String id) => _db.collection('chatRooms').doc(id).delete();

  static Stream<List<ChatMessage>> roomMessages(String roomId) => _db
      .collection('chatRooms')
      .doc(roomId)
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(ChatMessage.fromDoc).toList());

  static Future<void> sendRoomMessage(String roomId, String uid, String text) =>
      _db.collection('chatRooms').doc(roomId).collection('messages').add({'senderId': uid, 'text': text, 'createdAt': FieldValue.serverTimestamp()});

  static Future<void> deleteRoomMessage(String roomId, String id) =>
      _db.collection('chatRooms').doc(roomId).collection('messages').doc(id).delete();

  static Stream<List<Conversation>> conversations(String uid) =>
      _db.collection('conversations').where('participantIds', arrayContains: uid).snapshots().map((s) {
        final list = s.docs.map((d) {
          final m = d.data();
          final ids = (m['participantIds'] as List?)?.whereType<String>().toList() ?? <String>[];
          return Conversation(d.id, ids, '${m['lastMessage'] ?? ''}', m['lastSenderId'] as String?, _t(m['updatedAt']));
        }).where((c) => c.lastMessage.isNotEmpty).toList();
        list.sort((a, b) => (b.updatedAt ?? DateTime.now()).compareTo(a.updatedAt ?? DateTime.now()));
        return list;
      });

  static Stream<List<ChatMessage>> directMessages(String conversationId) => _db
      .collection('conversations')
      .doc(conversationId)
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(ChatMessage.fromDoc).toList());

  /// Sends a direct message. The conversation is created first when it is new, then the message and the
  /// conversation's "last message" are written together, which is exactly what firestore.rules require.
  static Future<void> sendDirect(String uid, String otherId, String text) async {
    final id = conversationIdFor(uid, otherId);
    final convo = _db.collection('conversations').doc(id);
    final existing = await convo.get();
    if (!existing.exists) {
      final ids = [uid, otherId]..sort();
      await convo.set({
        'participantIds': ids,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'lastMessage': '',
        'lastMessageId': null,
        'lastSenderId': null,
      });
    }
    final msg = convo.collection('messages').doc();
    final batch = _db.batch();
    batch.set(msg, {'senderId': uid, 'text': text, 'createdAt': FieldValue.serverTimestamp()});
    batch.update(convo, {
      'updatedAt': FieldValue.serverTimestamp(),
      'lastMessage': text,
      'lastMessageId': msg.id,
      'lastSenderId': uid,
    });
    await batch.commit();
  }
}

/// Admin-only actions. Admins are added in the Firebase console, never from the app.
class AdminRepo {
  static Stream<List<Map<String, dynamic>>> bans() => _db.collection('bans').snapshots().map((s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList());

  /// Removes a member: records the ban, frees the tasks they held, and deletes their profile.
  static Future<void> kick(String adminUid, String memberId, List<String> heldTaskIds) async {
    final snap = await _db.collection('members').doc(memberId).get();
    final m = snap.data();
    if (m == null) throw AppError('That member no longer exists.');
    final batch = _db.batch();
    batch.set(_db.collection('bans').doc(memberId), {
      'name': m['name'],
      'email': m['email'],
      'phone': m['phone'],
      'memberCreatedAt': m['createdAt'],
      'bannedBy': adminUid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    for (final id in heldTaskIds) {
      batch.update(_db.collection('tasks').doc(id), {'assigneeId': null});
    }
    batch.delete(_db.collection('members').doc(memberId));
    await batch.commit();
  }

  /// Lets a removed person back in and restores their profile exactly as it was.
  static Future<void> unban(String banId) async {
    final snap = await _db.collection('bans').doc(banId).get();
    final b = snap.data();
    if (b == null) return;
    final batch = _db.batch();
    batch.delete(_db.collection('bans').doc(banId));
    final phone = b['phone'];
    if (phone is String && phone.isNotEmpty) {
      batch.set(_db.collection('members').doc(banId), {
        'name': b['name'],
        'email': b['email'],
        'phone': phone,
        'createdAt': b['memberCreatedAt'],
      });
    }
    await batch.commit();
  }
}

String? currentUid() => FirebaseAuth.instance.currentUser?.uid;
