import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'models.dart';

FirebaseFirestore get _db => FirebaseFirestore.instance;

/// An error whose message is already fit to show to a person.
class AppError implements Exception {
  AppError(this.message);
  final String message;
  @override
  String toString() => message;
}

String friendlyError(Object e) {
  if (e is AppError) return e.message;
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'That email and password don\'t match.';
      case 'email-already-in-use':
        return 'An account with that email already exists. Try logging in.';
      case 'weak-password':
        return 'Choose a password with at least 6 characters.';
      case 'invalid-email':
        return 'That email address doesn\'t look right.';
      case 'too-many-requests':
        return 'Too many tries. Wait a bit and try again.';
      case 'network-request-failed':
        return 'No connection. Check your internet and try again.';
      default:
        return 'Couldn\'t sign you in. Please try again.';
    }
  }
  if (e is FirebaseException) {
    switch (e.code) {
      case 'permission-denied':
        return 'You don\'t have permission to do that.';
      case 'unavailable':
        return 'No connection. Check your internet and try again.';
      case 'not-found':
        return 'That no longer exists.';
    }
  }
  return 'Something went wrong. Please try again.';
}

/// Live copies of the community's members, issues and tasks, kept up to date while someone is signed in.
class AppData extends ChangeNotifier {
  List<Member> members = [];
  List<Issue> issues = [];
  List<Task> tasks = [];
  bool _m = false, _i = false, _t = false;
  Object? error;
  final List<StreamSubscription<dynamic>> _subs = [];

  bool get loaded => _m && _i && _t;

  void start() {
    _subs.add(_db.collection('members').snapshots().listen((s) {
      members = s.docs.map(Member.fromDoc).toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _m = true;
      notifyListeners();
    }, onError: _fail));
    _subs.add(_db.collection('issues').snapshots().listen((s) {
      issues = s.docs.map(Issue.fromDoc).toList();
      _i = true;
      notifyListeners();
    }, onError: _fail));
    _subs.add(_db.collection('tasks').snapshots().listen((s) {
      tasks = s.docs.map(Task.fromDoc).toList();
      _t = true;
      notifyListeners();
    }, onError: _fail));
  }

  void _fail(Object e) {
    error = e;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  Member? memberById(String? id) {
    if (id == null) return null;
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  Issue? issueById(String? id) {
    if (id == null) return null;
    for (final i in issues) {
      if (i.id == id) return i;
    }
    return null;
  }

  Task? taskById(String? id) {
    if (id == null) return null;
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  String nameOf(String? id) => memberById(id)?.name ?? 'a former member';
  List<Task> tasksFor(String issueId) => tasks.where((t) => t.issueId == issueId).toList();
}

/// Every change to the database goes through here. The fields match firestore.rules exactly.
class Repo {
  static Future<T> _w<T>(Future<T> f) => f.timeout(
        const Duration(seconds: 12),
        onTimeout: () => throw AppError('Couldn\'t reach the server. Check your internet and try again.'),
      );

  static Future<void> saveNewMember(String uid, {required String name, required String email, required String phone}) =>
      _w(_db.collection('members').doc(uid).set({
        'name': name,
        'email': email,
        'phone': phone,
        'createdAt': FieldValue.serverTimestamp(),
      }));

  static Future<void> updateMember(String uid, Map<String, Object?> patch) =>
      _w(_db.collection('members').doc(uid).update(patch));

  static Future<String> createIssue(String uid,
      {required String title, required String description, required String status, String? dueDate}) async {
    final ref = await _w(_db.collection('issues').add({
      'title': title,
      'description': description,
      'status': status,
      'dueDate': dueDate,
      'ownerId': uid,
      'createdAt': FieldValue.serverTimestamp(),
    }));
    return ref.id;
  }

  static Future<void> updateIssue(String id, Map<String, Object?> patch) =>
      _w(_db.collection('issues').doc(id).update(patch));

  /// Deletes an issue together with its tasks (the issue's owner or an admin may do this).
  static Future<void> deleteIssue(String issueId, List<String> taskIds) {
    final batch = _db.batch();
    for (final id in taskIds) {
      batch.delete(_db.collection('tasks').doc(id));
    }
    batch.delete(_db.collection('issues').doc(issueId));
    return _w(batch.commit());
  }

  static Future<String> createTask(String uid,
      {required String issueId,
      required String title,
      required String description,
      required String status,
      String? assigneeId,
      String? dueDate}) async {
    final ref = await _w(_db.collection('tasks').add({
      'issueId': issueId,
      'title': title,
      'description': description,
      'status': status,
      'assigneeId': assigneeId,
      'dueDate': dueDate,
      'createdBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
    }));
    return ref.id;
  }

  static Future<void> updateTask(String id, Map<String, Object?> patch) =>
      _w(_db.collection('tasks').doc(id).update(patch));

  static Future<void> takeTask(String id, String uid) async {
    try {
      await _w(_db.collection('tasks').doc(id).update({'assigneeId': uid}));
    } on FirebaseException catch (e) {
      // The rules only refuse this when someone else claimed the task first.
      if (e.code == 'permission-denied') throw AppError('Someone else just took this task.');
      rethrow;
    }
  }

  static Future<void> deleteTask(String id) => _w(_db.collection('tasks').doc(id).delete());

  // Comments live in "comments" (on a task) and "issueComments" (on an issue).
  /// Returns the new comment's id (the assistant needs it for Undo).
  static Future<String> addComment(String collection, String parentField, String parentId, String uid, String text) async {
    final ref = await _w(_db.collection(collection).add({
      parentField: parentId,
      'authorId': uid,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    }));
    return ref.id;
  }

  static Future<void> updateComment(String collection, String id, String text) =>
      _w(_db.collection(collection).doc(id).update({'text': text}));

  static Future<void> deleteComment(String collection, String id) => _w(_db.collection(collection).doc(id).delete());

  static Stream<List<Comment>> comments(String collection, String parentField, String parentId) {
    return _db.collection(collection).where(parentField, isEqualTo: parentId).snapshots().map((s) {
      final list = s.docs.map(Comment.fromDoc).toList();
      list.sort((a, b) => (a.createdAt ?? DateTime.now()).compareTo(b.createdAt ?? DateTime.now()));
      return list;
    });
  }
}
