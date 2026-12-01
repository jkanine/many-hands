import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? setupError;
  if (!DefaultFirebaseOptions.isConfigured) {
    setupError = 'This app isn\'t connected to Firebase yet. Open lib/firebase_options.dart and paste in the '
        'app id and API key for this platform (see README.md), then build again.';
  } else {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    } catch (e) {
      setupError = 'Couldn\'t start Firebase: $e';
    }
  }
  runApp(ManyHandsApp(setupError: setupError));
}

class ManyHandsApp extends StatelessWidget {
  const ManyHandsApp({super.key, this.setupError});
  final String? setupError;

  static const _seed = Color(0xFF1F5E4E);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Many Hands',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: _seed), useMaterial3: true),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _seed, brightness: Brightness.dark),
        useMaterial3: true,
      ),
      home: setupError != null
          ? SetupScreen(message: setupError!)
          : StreamBuilder<User?>(
              stream: FirebaseAuth.instance.authStateChanges(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Scaffold(body: Center(child: CircularProgressIndicator()));
                }
                final user = snapshot.data;
                if (user == null) return const AuthScreen();
                return SessionGate(key: ValueKey(user.uid), user: user);
              },
            ),
    );
  }
}

class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.handshake_outlined, size: 56),
            const SizedBox(height: 16),
            Text('Almost ready', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
          ]),
        ),
      ),
    );
  }
}
