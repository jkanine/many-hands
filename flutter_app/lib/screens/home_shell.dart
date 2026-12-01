import 'package:flutter/material.dart';

import '../session.dart';
import 'assistant_screen.dart';
import 'chat_screen.dart';
import 'home_screen.dart';
import 'issues_screen.dart';
import 'me_screen.dart';
import 'members_screen.dart';

/// The signed-in app: five tabs, plus a floating button for the AI assistant.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  static const _pages = <Widget>[HomeScreen(), IssuesScreen(), MembersScreen(), ChatScreen(), MeScreen()];

  @override
  Widget build(BuildContext context) {
    final data = Session.of(context).data;
    return Scaffold(
      body: data.error != null && !data.loaded
          ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Couldn\'t load the community. Check your connection and sign in again.')))
          : IndexedStack(index: _tab, children: _pages),
      floatingActionButton: _tab == 4
          ? null
          : FloatingActionButton(
              tooltip: 'Ask the assistant',
              onPressed: () => openScreen(context, const AssistantScreen()),
              child: const Icon(Icons.auto_awesome),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.flag_outlined), selectedIcon: Icon(Icons.flag), label: 'Issues'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Members'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Chat'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Me'),
        ],
      ),
    );
  }
}
