import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase settings for the "many-hands-a3777" project (the same project the Many Hands website uses).
///
/// Android and iOS apps need their OWN app id and API key. Register each app in the Firebase console
/// (Project settings > Your apps > Add app), then paste the values below. See README.md.
/// These values are public by design; security comes from firestore.rules.
class DefaultFirebaseOptions {
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCkHsgf1pCGTfrwak8Bg3bi2aQop8QvHwI',
    appId: '1:575702376545:web:bb5261497d3a11f5950a20',
    messagingSenderId: '575702376545',
    projectId: 'many-hands-a3777',
    authDomain: 'many-hands-a3777.firebaseapp.com',
    storageBucket: 'many-hands-a3777.firebasestorage.app',
  );

  // Android package name: com.manyhands.many_hands
  // apiKey = "current_key" and appId = "mobilesdk_app_id" from google-services.json.
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAZgymqA3eu4TDoS3oLRRhgTc1soo9g7nA',
    appId: '1:575702376545:android:39bd0a42b65b6957950a20',
    messagingSenderId: '575702376545',
    projectId: 'many-hands-a3777',
    storageBucket: 'many-hands-a3777.firebasestorage.app',
  );

  // iOS bundle id: com.manyhands.manyHands
  // apiKey = "API_KEY" and appId = "GOOGLE_APP_ID" from GoogleService-Info.plist.
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'PASTE_IOS_API_KEY',
    appId: 'PASTE_IOS_APP_ID',
    messagingSenderId: '575702376545',
    projectId: 'many-hands-a3777',
    storageBucket: 'many-hands-a3777.firebasestorage.app',
    iosBundleId: 'com.manyhands.manyHands',
  );

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return web;
    }
  }

  /// False until the Android or iOS values above have been pasted in.
  static bool get isConfigured {
    final o = currentPlatform;
    return !o.apiKey.startsWith('PASTE_') && !o.appId.startsWith('PASTE_');
  }
}
