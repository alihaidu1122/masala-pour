import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../firebase/firebase_bootstrap.dart';

/// Thin Crashlytics / debug wrapper. Never throws into gameplay.
abstract final class ErrorReporter {
  static bool _crashlyticsReady = false;
  static String _appVersion = 'unknown';
  static String? _screen;
  static int? _level;

  /// Whether Crashlytics collection is available this session.
  static bool get isReady => _crashlyticsReady;

  /// Current UI screen label (non-sensitive).
  static String? get currentScreen => _screen;

  /// Current campaign / daily level id when in a puzzle.
  static int? get currentLevel => _level;

  /// Enables Crashlytics after Firebase Core is ready; sets version keys.
  static Future<void> initialize() async {
    if (!FirebaseBootstrap.isReady) return;
    if (kIsWeb) return;

    try {
      final crash = FirebaseCrashlytics.instance;
      // Collect in profile/release; keep debug collection on so QA can verify.
      await crash.setCrashlyticsCollectionEnabled(true);

      final info = await PackageInfo.fromPlatform();
      _appVersion = '${info.version}+${info.buildNumber}';
      await crash.setCustomKey('app_version', _appVersion);
      await crash.setCustomKey(
        'build_mode',
        kReleaseMode ? 'release' : 'debug',
      );

      _crashlyticsReady = true;
    } catch (e, st) {
      debugPrint('ErrorReporter init failed: $e\n$st');
      _crashlyticsReady = false;
    }
  }

  /// Updates the active screen name for crash context.
  static Future<void> setScreen(String? name) async {
    _screen = name;
    if (!_crashlyticsReady || name == null) return;
    try {
      await FirebaseCrashlytics.instance.setCustomKey('screen', name);
    } catch (_) {}
  }

  /// Updates the active level id for crash context (null clears).
  static Future<void> setLevel(int? level) async {
    _level = level;
    if (!_crashlyticsReady) return;
    try {
      final crash = FirebaseCrashlytics.instance;
      if (level == null) {
        await crash.setCustomKey('level', -1);
      } else {
        await crash.setCustomKey('level', level);
      }
    } catch (_) {}
  }

  /// Records a Flutter framework error without rethrowing.
  static void recordFlutterError(FlutterErrorDetails details) {
    FlutterError.presentError(details);
    if (!_crashlyticsReady) {
      debugPrint('FlutterError: ${details.exceptionAsString()}');
      return;
    }
    try {
      FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    } catch (e) {
      debugPrint('Crashlytics recordFlutterError failed: $e');
    }
  }

  /// Records an async / platform zone error.
  static bool recordZoneError(Object error, StackTrace stack) {
    recordNonFatal(error, stack, reason: 'zone_uncaught', fatal: true);
    return true;
  }

  /// Records a recoverable (or fatal) exception for monitoring.
  static void recordNonFatal(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
    Map<String, Object?>? context,
  }) {
    debugPrint(
      'ErrorReporter${fatal ? '(fatal)' : ''}'
      '${reason != null ? ' [$reason]' : ''}: $error',
    );
    if (!_crashlyticsReady) return;
    try {
      final crash = FirebaseCrashlytics.instance;
      if (reason != null) {
        crash.log(reason);
      }
      if (context != null) {
        for (final e in context.entries) {
          if (e.value != null) {
            crash.setCustomKey(e.key, e.value!);
          }
        }
      }
      crash.recordError(
        error,
        stack ?? StackTrace.current,
        reason: reason,
        fatal: fatal,
      );
    } catch (e) {
      debugPrint('Crashlytics recordError failed: $e');
    }
  }

  /// Breadcrumb-style log line (kept short, no PII).
  static void log(String message) {
    debugPrint('ErrorReporter.log: $message');
    if (!_crashlyticsReady) return;
    try {
      FirebaseCrashlytics.instance.log(message);
    } catch (_) {}
  }

  /// Debug-only: forces a Crashlytics fatal crash for console verification.
  static Future<void> testCrash() async {
    assert(() {
      return true;
    }());
    if (kReleaseMode) return;
    if (!_crashlyticsReady) {
      debugPrint('testCrash: Crashlytics not ready');
      return;
    }
    FirebaseCrashlytics.instance.crash();
  }
}
