import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'data.dart';
import 'models.dart';
import 'screens/finish_profile_screen.dart';
import 'screens/home_shell.dart';
import 'screens/removed_screen.dart';

/// Who is signed in, and the community's live data. Pushed screens get their own copy through openScreen().
class Session extends InheritedWidget {
  const Session({
    super.key,
    required this.user,
    required this.member,
    required this.isAdmin,
    required this.data,
    required super.child,
  });

  final User user;
  final Member member;
  final bool isAdmin;
  final AppData data;

  static Session of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Session>()!;

  Session wrap(Widget child) => Session(user: user, member: member, isAdmin: isAdmin, data: data, child: child);

  @override
  bool updateShouldNotify(Session old) => member != old.member || isAdmin != old.isAdmin || user.uid != old.user.uid;
}

/// Opens a screen on top of the current one, keeping the session available inside it.
Future<T?> openScreen<T>(BuildContext context, Widget screen) {
  final session = Session.of(context);
  return Navigator.of(context).push<T>(MaterialPageRoute<T>(builder: (_) => session.wrap(screen)));
}

/// Waits for the member's profile, ban and admin records, then shows the right screen.
class SessionGate extends StatefulWidget {
  const SessionGate({super.key, required this.user});
  final User user;

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  final AppData _data = AppData();
  final List<StreamSubscription<dynamic>> _subs = [];
  bool? _banned;
  bool _memberLoaded = false;
  Member? _member;
  bool _admin = false;

  @override
  void initState() {
    super.initState();
    final db = FirebaseFirestore.instance;
    final uid = widget.user.uid;
    _subs.add(db.collection('bans').doc(uid).snapshots().listen((s) {
      if (mounted) setState(() => _banned = s.exists);
    }, onError: (_) {
      if (mounted) setState(() => _banned = false);
    }));
    _subs.add(db.collection('members').doc(uid).snapshots().listen((s) {
      if (!mounted) return;
      setState(() {
        _member = s.exists ? Member.fromMap(s.id, s.data()!) : null;
        _memberLoaded = true;
      });
    }, onError: (_) {
      // Removed people can't read the member list; the ban screen covers that case.
      if (mounted) setState(() => _memberLoaded = true);
    }));
    _subs.add(db.collection('admins').doc(uid).snapshots().listen((s) {
      if (mounted) setState(() => _admin = s.exists);
    }, onError: (_) {}));
    _data.start();
    _data.addListener(_onData);
  }

  void _onData() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _data.removeListener(_onData);
    _data.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_banned == true) return const RemovedScreen();
    if (_banned == null || !_memberLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final member = _member;
    if (member == null) return FinishProfileScreen(user: widget.user);
    return Session(
      user: widget.user,
      member: member,
      isAdmin: _admin,
      data: _data,
      child: const HomeShell(),
    );
  }
}
