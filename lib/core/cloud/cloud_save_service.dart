import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../firebase/firebase_bootstrap.dart';
import '../kitchen/kitchen_state.dart';
import '../kitchen/kitchen_transactions.dart';
import '../monitoring/error_reporter.dart';
import '../storage/save_lock.dart';
import '../storage/save_service.dart';
import 'save_merge.dart';

/// Backs up the local save to Firestore and restores it after a reinstall.
///
/// - Signs in anonymously (silently, no UI).
/// - The backup lives at `players/{key}`, where `key` is a SHA-256 hash of a
///   phone id that survives uninstall/reinstall (Android ANDROID_ID; on iOS a
///   random id kept in the Keychain). The anonymous user id is NOT used as
///   the key because it changes after a reinstall.
/// - Nothing is uploaded until the backup has been checked once, so a fresh
///   install can never overwrite a player's cloud progress.
/// - When the player signs in with Google or Apple ([AccountService]), the
///   save is also kept at `accounts/{uid}`, so it follows them to any phone.
class CloudSaveService with WidgetsBindingObserver {
  CloudSaveService._();

  /// Shared instance.
  static final CloudSaveService instance = CloudSaveService._();

  static const _channel = MethodChannel('masala/device_id');
  static const _salt = 'masala-pour-backup-v1';

  DocumentReference<Map<String, dynamic>>? _doc;
  bool _restoreChecked = false;
  Timer? _debounce;

  /// Goes up each time a cloud save changed the local save, so screens that
  /// already read the save (coins, level) can refresh. This happens when the
  /// backup arrives after the start-up wait, or after signing in.
  final ValueNotifier<int> mergeCount = ValueNotifier(0);

  /// The signed-in account's backup, or null while anonymous.
  DocumentReference<Map<String, dynamic>>? get _accountDoc {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return null;
    return FirebaseFirestore.instance.collection('accounts').doc(user.uid);
  }

  /// After signing in: merges the account's backup into this phone (best of
  /// both) and uploads the result to the account and the phone backup.
  Future<void> syncAccount() async {
    final doc = _accountDoc;
    if (doc == null) return;
    try {
      final snap = await doc.get(const GetOptions(source: Source.server));
      await _mergeIn(snap.data()?['save']);
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'account_restore_failed');
    }
    _restoreChecked = true;
    await uploadNow();
  }

  /// Merges a cloud save map into the local save. Returns true when the
  /// cloud was ahead.
  ///
  /// Runs inside the shared [SaveLock], so no coin change can slip in
  /// between reading the local save and writing the merged one. When the
  /// merge touches Dadi's Kitchen, its final coins and kitchen are first
  /// written to the kitchen recovery file, so a crash mid-merge is finished
  /// at the next launch instead of charging an ingredient twice.
  Future<bool> _mergeIn(Object? raw) async {
    if (raw is! Map) return false;
    return SaveLock.run(() async {
      final save = SaveService.instance;
      final local = save.exportSnapshot();
      final cloud = <String, Object>{
        for (final e in raw.entries)
          if (e.value != null) '${e.key}': e.value as Object,
      };
      final merged = SaveMerge.merge(local, cloud);
      final changed = {
        for (final e in merged.entries)
          if (!_same(local[e.key], e.value)) e.key: e.value,
      };
      if (changed.isNotEmpty) {
        final kitchen = merged[KitchenState.saveKey];
        final journaled = kitchen is String && KitchenTransactions.isConfigured;
        if (journaled) {
          await KitchenTransactions.instance.beginMerge(
            coins: (merged['coins'] as int?) ?? 0,
            kitchen: kitchen,
          );
        }
        await save.importSnapshot(changed);
        if (journaled) await KitchenTransactions.instance.endMerge();
        mergeCount.value++;
      }
      return SaveMerge.cloudIsAhead(local, cloud);
    });
  }

  /// Whether cloud backup is running.
  bool get isActive => _doc != null && _restoreChecked;

  /// Starts Firebase, signs in, and restores this phone's backup.
  ///
  /// Returns true when the local save changed because the cloud was ahead.
  /// Safe to call on unsupported platforms (does nothing).
  Future<bool> startAndRestore() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return false;
    try {
      final ok = await FirebaseBootstrap.ensureInitialized();
      if (!ok) {
        ErrorReporter.log('CloudSave skipped: Firebase not ready');
        return false;
      }
      final auth = FirebaseAuth.instance;
      if (auth.currentUser == null) {
        try {
          await auth.signInAnonymously();
        } catch (e, st) {
          ErrorReporter.recordNonFatal(e, st, reason: 'anon_auth_failed');
          return false;
        }
      }

      final stableId = await _channel.invokeMethod<String>('getStableId');
      if (stableId == null || stableId.isEmpty) {
        ErrorReporter.log('CloudSave: empty stable device id');
        return false;
      }
      final key = sha256.convert(utf8.encode('$_salt:$stableId')).toString();
      _doc = FirebaseFirestore.instance.collection('players').doc(key);

      WidgetsBinding.instance.addObserver(this);
      SaveService.onChanged = scheduleUpload;
      return await _restore();
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'cloud_save_start_failed');
      return false;
    }
  }

  Future<bool> _restore() async {
    final doc = _doc;
    if (doc == null) return false;
    try {
      final snap = await doc.get(const GetOptions(source: Source.server));
      _restoreChecked = true;
      var ahead = await _mergeIn(snap.data()?['save']);
      // Signed in: the account's backup may be ahead (another phone).
      final account = _accountDoc;
      if (account != null) {
        try {
          final a = await account.get(const GetOptions(source: Source.server));
          ahead = await _mergeIn(a.data()?['save']) || ahead;
        } catch (e, st) {
          ErrorReporter.recordNonFatal(e, st, reason: 'account_restore_failed');
        }
      }
      unawaited(uploadNow());
      return ahead;
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'cloud_restore_failed');
      // Allow offline play; mark restore checked so local progress can upload later.
      _restoreChecked = true;
      return false;
    }
  }

  static bool _same(Object? a, Object? b) {
    if (a is List && b is List) return listEquals(a, b);
    return a == b;
  }

  /// Uploads a few seconds after the last change (batches rapid changes).
  void scheduleUpload() {
    if (!isActive) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 4), uploadNow);
  }

  /// Uploads the full local save now.
  Future<void> uploadNow() async {
    final doc = _doc;
    if (doc == null || !_restoreChecked) return;
    _debounce?.cancel();
    try {
      final save = SaveService.instance;
      final snapshot = {
        for (final e in save.exportSnapshot().entries)
          if (!e.key.startsWith('restarts_') &&
              !e.key.startsWith('level_undos_') &&
              !e.key.startsWith('saved_game'))
            e.key: e.value,
      };
      final data = {
        'save': snapshot,
        'level': save.currentLevel,
        'coins': save.coins,
        'platform': Platform.isIOS ? 'ios' : 'android',
        'uid': FirebaseAuth.instance.currentUser?.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await doc.set(data);
      final account = _accountDoc;
      if (account != null) await account.set(data);
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'cloud_upload_failed');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      if (_debounce?.isActive ?? false) unawaited(uploadNow());
    }
  }
}
