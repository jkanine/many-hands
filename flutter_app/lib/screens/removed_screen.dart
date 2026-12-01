import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class RemovedScreen extends StatelessWidget {
  const RemovedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.block, size: 56),
            const SizedBox(height: 16),
            Text('You\'ve been removed.', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            const Text(
              'An admin removed this account from the community. If you think this is a mistake, contact one of the organizers.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Log out')),
          ]),
        ),
      ),
    );
  }
}
