import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Initialises Firebase without letting a misconfigured or unreachable
/// backend take the whole app down.
///
/// If initialisation fails — no `firebase_options.dart` filled in, no network
/// at cold start, missing platform config — the app still boots and runs
/// purely against local storage; syncing simply stays disabled.
class FirebaseBootstrap {
  const FirebaseBootstrap._();

  static bool _isReady = false;
  static String? _failureReason;

  /// True when Firestore is usable.
  static bool get isReady => _isReady;

  /// Why Firebase is unavailable, for display in the UI. Null when ready.
  static String? get failureReason => _failureReason;

  static Future<void> ensureInitialized() async {
    if (_isReady) return;

    if (!DefaultFirebaseOptions.isConfigured) {
      _failureReason =
          'Firebase is not configured yet. Run `flutterfire configure` to '
          'generate lib/firebase_options.dart — the app runs offline-only '
          'until then.';
      return;
    }

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // This app owns its offline layer (Hive); Firestore's own cache is
      // turned off so there is exactly one source of truth on device.
      FirebaseFirestore.instance.settings =
          const Settings(persistenceEnabled: false);
      _isReady = true;
      _failureReason = null;
    } catch (error, stack) {
      _failureReason =
          'Could not connect to Firebase. Running in offline-only mode.';
      if (kDebugMode) {
        debugPrint('Firebase init failed: $error\n$stack');
      }
    }
  }
}
