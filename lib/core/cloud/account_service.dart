import 'dart:io' show Platform;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../monitoring/error_reporter.dart';
import 'cloud_save_service.dart';

/// Sign-in options for keeping progress across phones.
enum AccountProvider {
  /// Google account (Android and iOS).
  google,

  /// Apple ID (iOS only).
  apple,
}

/// What happened when the player tried to sign in.
enum AccountResult {
  /// Signed in; progress is saved to the account.
  success,

  /// The player closed the sign-in sheet.
  cancelled,

  /// The provider is not switched on in the Firebase console yet.
  notConfigured,

  /// No connection, or Firebase is not running.
  offline,

  /// Anything else.
  failed,
}

/// Links the player's anonymous save to a Google or Apple account so their
/// progress follows them to a new phone or a reinstall.
///
/// Linking keeps the same Firebase user, so nothing is lost. If the account
/// was already used on another phone, the player is signed in to that
/// account instead and the two saves are merged (best of both).
class AccountService {
  AccountService._();

  /// Shared instance.
  static final AccountService instance = AccountService._();

  /// Notifies listeners (settings screen) when the account changes.
  final ValueNotifier<int> revision = ValueNotifier(0);

  FirebaseAuth? get _auth {
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null; // Firebase not initialised (tests, desktop).
    }
  }

  /// Whether sign-in can be offered on this device.
  bool get isAvailable =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS) && _auth != null;

  /// Providers to show on this platform.
  List<AccountProvider> get providers => [
    AccountProvider.google,
    if (!kIsWeb && Platform.isIOS) AccountProvider.apple,
  ];

  /// Whether progress is saved to a Google or Apple account.
  bool get isSignedIn {
    final user = _auth?.currentUser;
    return user != null && !user.isAnonymous;
  }

  /// Email or name of the signed-in account, for display.
  String? get accountLabel {
    final user = _auth?.currentUser;
    if (user == null || user.isAnonymous) return null;
    final email = user.email ?? _providerEmail(user);
    return email ?? user.displayName ?? 'your account';
  }

  /// "Google" or "Apple" for the signed-in account.
  String? get providerName {
    final user = _auth?.currentUser;
    if (user == null || user.isAnonymous) return null;
    for (final p in user.providerData) {
      if (p.providerId == 'google.com') return 'Google';
      if (p.providerId == 'apple.com') return 'Apple';
    }
    return null;
  }

  static String? _providerEmail(User user) {
    for (final p in user.providerData) {
      if (p.email != null) return p.email;
    }
    return null;
  }

  /// Levels after which a "save your progress" reminder is due: 10, 25,
  /// 50, then every 50th. Each one shows once.
  static bool isReminderLevel(int level) =>
      level == 10 || level == 25 || (level >= 50 && level % 50 == 0);

  /// Whether to remind the player to sign in after finishing [level].
  bool shouldRemind(int level, Set<int> alreadyShown) =>
      isAvailable &&
      !isSignedIn &&
      CloudSaveService.instance.isActive &&
      isReminderLevel(level) &&
      !alreadyShown.contains(level);

  bool get _googleMissingOnIos {
    if (kIsWeb || !Platform.isIOS) return false;
    try {
      return (Firebase.app().options.iosClientId ?? '').isEmpty;
    } catch (_) {
      return true;
    }
  }

  /// Signs in with [provider], linking this phone's progress to it.
  Future<AccountResult> signIn(AccountProvider provider) async {
    final auth = _auth;
    if (auth == null || !isAvailable) return AccountResult.offline;
    // Without an iOS OAuth client in GoogleService-Info.plist, Firebase's
    // web sign-in aborts the app natively. Stop here until it is set up.
    if (provider == AccountProvider.google && _googleMissingOnIos) {
      return AccountResult.notConfigured;
    }
    final authProvider = switch (provider) {
      AccountProvider.google => GoogleAuthProvider()..addScope('email'),
      AccountProvider.apple => AppleAuthProvider()..addScope('email'),
    };
    try {
      final current = auth.currentUser;
      if (current != null && current.isAnonymous) {
        try {
          await current.linkWithProvider(authProvider);
        } on FirebaseAuthException catch (e) {
          if (!_alreadyUsed(e.code)) rethrow;
          // This account already has progress from another phone: switch
          // to it. The merge below keeps the best of both saves.
          final cred = e.credential;
          if (cred != null) {
            await auth.signInWithCredential(cred);
          } else {
            await auth.signInWithProvider(authProvider);
          }
        }
      } else {
        await auth.signInWithProvider(authProvider);
      }
      await CloudSaveService.instance.syncAccount();
      revision.value++;
      return AccountResult.success;
    } on FirebaseAuthException catch (e, st) {
      final result = _resultFor(e.code);
      if (result == AccountResult.failed) {
        ErrorReporter.recordNonFatal(e, st, reason: 'account_sign_in_failed');
      }
      return result;
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'account_sign_in_failed');
      return AccountResult.failed;
    }
  }

  /// Signs out of the account. This phone keeps its progress and goes back
  /// to its anonymous backup.
  Future<void> signOut() async {
    final auth = _auth;
    if (auth == null) return;
    try {
      await auth.signOut();
      await auth.signInAnonymously();
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'account_sign_out_failed');
    }
    revision.value++;
  }

  static bool _alreadyUsed(String code) =>
      code == 'credential-already-in-use' ||
      code == 'email-already-in-use' ||
      code == 'account-exists-with-different-credential';

  /// Maps a Firebase error code to a result the UI can explain.
  @visibleForTesting
  static AccountResult resultFor(String code) => _resultFor(code);

  static AccountResult _resultFor(String code) => switch (code) {
    'canceled' ||
    'cancelled' ||
    'web-context-canceled' ||
    'web-context-cancelled' ||
    'popup-closed-by-user' ||
    'user-cancelled' => AccountResult.cancelled,
    'operation-not-allowed' ||
    'invalid-oauth-client-id' ||
    'missing-or-invalid-nonce' ||
    'internal-error' => AccountResult.notConfigured,
    'network-request-failed' => AccountResult.offline,
    _ => AccountResult.failed,
  };

  /// Short message for a failed [result].
  static String messageFor(AccountResult result) => switch (result) {
    AccountResult.success => 'Progress saved to your account.',
    AccountResult.cancelled => 'Sign-in cancelled.',
    AccountResult.notConfigured =>
      'Sign-in is not available yet. Your progress is still backed up on '
          'this phone.',
    AccountResult.offline => 'No connection. Try again when you are online.',
    AccountResult.failed => 'Could not sign in. Please try again.',
  };
}
