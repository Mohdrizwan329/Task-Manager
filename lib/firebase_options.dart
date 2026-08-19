// ---------------------------------------------------------------------------
// PLACEHOLDER — replace this file with the one generated for your project.
//
//   dart pub global activate flutterfire_cli
//   flutterfire configure --project=<your-firebase-project-id>
//
// That command overwrites this file with real credentials for every platform
// you select. Until it does, [DefaultFirebaseOptions.isConfigured] returns
// false and the app runs offline-only against local storage — no crash, and
// every screen stays usable.
// ---------------------------------------------------------------------------

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Per-platform Firebase credentials.
class DefaultFirebaseOptions {
  const DefaultFirebaseOptions._();

  /// Sentinel used by every placeholder value below.
  static const String _unset = 'REPLACE_ME';

  /// False while this file still holds placeholder credentials.
  static bool get isConfigured {
    try {
      final options = currentPlatform;
      return !options.apiKey.contains(_unset) &&
          !options.projectId.contains(_unset) &&
          !options.appId.contains(_unset);
    } catch (_) {
      return false;
    }
  }

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      TargetPlatform.iOS => ios,
      TargetPlatform.macOS => macos,
      TargetPlatform.windows => windows,
      TargetPlatform.linux => web,
      _ => web,
    };
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: '${_unset}_ANDROID_API_KEY',
    appId: '${_unset}_ANDROID_APP_ID',
    messagingSenderId: '${_unset}_SENDER_ID',
    projectId: '${_unset}_PROJECT_ID',
    storageBucket: '${_unset}_PROJECT_ID.appspot.com',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: '${_unset}_IOS_API_KEY',
    appId: '${_unset}_IOS_APP_ID',
    messagingSenderId: '${_unset}_SENDER_ID',
    projectId: '${_unset}_PROJECT_ID',
    storageBucket: '${_unset}_PROJECT_ID.appspot.com',
    iosBundleId: 'com.example.taskmanager',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: '${_unset}_MACOS_API_KEY',
    appId: '${_unset}_MACOS_APP_ID',
    messagingSenderId: '${_unset}_SENDER_ID',
    projectId: '${_unset}_PROJECT_ID',
    storageBucket: '${_unset}_PROJECT_ID.appspot.com',
    iosBundleId: 'com.example.taskmanager',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: '${_unset}_WINDOWS_API_KEY',
    appId: '${_unset}_WINDOWS_APP_ID',
    messagingSenderId: '${_unset}_SENDER_ID',
    projectId: '${_unset}_PROJECT_ID',
    storageBucket: '${_unset}_PROJECT_ID.appspot.com',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: '${_unset}_WEB_API_KEY',
    appId: '${_unset}_WEB_APP_ID',
    messagingSenderId: '${_unset}_SENDER_ID',
    projectId: '${_unset}_PROJECT_ID',
    storageBucket: '${_unset}_PROJECT_ID.appspot.com',
    authDomain: '${_unset}_PROJECT_ID.firebaseapp.com',
  );
}
