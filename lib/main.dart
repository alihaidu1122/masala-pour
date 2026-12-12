import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'ui/screens/splash_screen.dart';
import 'core/ads/ad_service.dart';
import 'core/ads/consent_service.dart';
import 'core/audio/sound_service.dart';
import 'core/cloud/cloud_save_service.dart';
import 'core/firebase/firebase_bootstrap.dart';
import 'core/kitchen/kitchen_transactions.dart';
import 'core/monitoring/error_reporter.dart';
import 'core/notifications/notification_service.dart';
import 'core/remote_config/remote_config_service.dart';
import 'core/storage/save_service.dart';
import 'ui/screens/save_recovery_screen.dart';

Future<void> main() async {
  await runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    await SaveService.init();

    // Finish any coin/kitchen change that a crash interrupted, before the
    // cloud restore or any screen reads the save. If it can't be finished,
    // nothing else may touch the save: show a retry screen instead.
    KitchenTransactions.configureForApp(await getApplicationSupportDirectory());
    if (!await _recoverSave()) {
      runApp(SaveRecoveryApp(retry: _recoverSave, onRecovered: _start));
      return;
    }
    await _start();
  }, ErrorReporter.recordZoneError);
}

/// Tries the kitchen recovery up to three times.
Future<bool> _recoverSave() async {
  for (var attempt = 0; attempt < 3; attempt++) {
    if (await KitchenTransactions.instance.recover()) return true;
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
  return false;
}

/// Starts Firebase, restores the cloud save and runs the game.
Future<void> _start() async {
  final firebaseOk = await FirebaseBootstrap.ensureInitialized();
  if (firebaseOk) {
    await ErrorReporter.initialize();
  } else if (FirebaseBootstrap.lastError != null) {
    ErrorReporter.recordNonFatal(
      FirebaseBootstrap.lastError!,
      StackTrace.current,
      reason: 'firebase_init_failed',
    );
  }

  FlutterError.onError = ErrorReporter.recordFlutterError;
  PlatformDispatcher.instance.onError = (error, stack) {
    ErrorReporter.recordZoneError(error, stack);
    return true;
  };

  // Restore this phone's cloud backup before the UI reads the save. Capped so
  // a slow or missing network never blocks the launch for long; uploads only
  // start once the backup has been checked.
  // Runs behind the logo screen, which waits for it (at most 3 seconds); a
  // backup that lands later still refreshes coins, level and kitchen.
  SplashScreen.waitFor = CloudSaveService.instance.startAndRestore().timeout(
    const Duration(seconds: 3),
    onTimeout: () => false,
  );

  final remoteConfig = RemoteConfigService();
  await remoteConfig.fetch();

  final adService = AdService(
    consent: ConsentService(),
    policy: remoteConfig.interstitialPolicy,
  );

  // Ads init in background so splash is not blocked.
  unawaited(adService.initialize());
  unawaited(SoundService().preload());
  // Reminders and push messages; never blocks the launch.
  unawaited(NotificationService.instance.init());

  runApp(
    ProviderScope(
      overrides: [
        adServiceProvider.overrideWithValue(adService),
        remoteConfigProvider.overrideWithValue(remoteConfig),
      ],
      child: const MasalaSortApp(),
    ),
  );
}
