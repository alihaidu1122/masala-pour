import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// One-shot Firebase Core initialization for mobile targets.
abstract final class FirebaseBootstrap {
  static bool _attempted = false;
  static bool _ready = false;
  static Object? lastError;

  /// Whether [Firebase.initializeApp] succeeded this process.
  static bool get isReady => _ready;

  /// Initializes Firebase if needed. Safe to call multiple times.
  ///
  /// Returns false on unsupported platforms or when init fails (logged).
  static Future<bool> ensureInitialized() async {
    if (_ready) return true;
    if (_attempted) return _ready;
    _attempted = true;

    if (kIsWeb) return false;

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _ready = true;
      lastError = null;
      return true;
    } catch (e, st) {
      lastError = e;
      debugPrint('FirebaseBootstrap failed: $e\n$st');
      return false;
    }
  }
}
