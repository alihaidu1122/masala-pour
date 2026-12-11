import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/ads_config.dart';
import '../ads/interstitial_policy.dart';
import '../kitchen/kitchen_catalog.dart';
import '../monitoring/error_reporter.dart';

/// Remote Config knobs with local defaults.
///
/// [fetch] reads Firebase Remote Config when Firebase is ready; every value
/// keeps its local default when it is missing, invalid, or offline.
/// Must not import `lib/game/`.
class RemoteConfigService {
  /// Creates a remote config service with [AdsConfig] defaults.
  RemoteConfigService({
    this.interstitialStartLevel = AdsConfig.interstitialStartLevel,
    this.interstitialEveryNLevels = AdsConfig.interstitialEveryNLevels,
    this.interstitialMinSeconds = AdsConfig.interstitialMinSeconds,
    this.freeUndosPerLevel = AdsConfig.freeUndosPerLevel,
    this.kitchen = KitchenCatalog.defaults,
  });

  /// Remote Config keys for Dadi's Kitchen.
  static const String kitchenEnabledKey = 'kitchen_enabled';

  /// JSON object of ingredient id → price (see [KitchenCatalog.fromRemote]).
  static const String kitchenPricesKey = 'kitchen_prices';

  /// Levels to finish before the kitchen opens.
  static const String kitchenUnlockLevelKey = 'kitchen_unlock_level';

  /// Remote Config keys for between-level ads.
  static const String adStartLevelKey = 'interstitial_start_level';
  static const String adEveryNLevelsKey = 'interstitial_every_n_levels';
  static const String adMinSecondsKey = 'interstitial_min_seconds';

  int interstitialStartLevel;
  int interstitialEveryNLevels;
  int interstitialMinSeconds;
  int freeUndosPerLevel;

  /// Kitchen recipes, prices and on/off switch.
  KitchenCatalog kitchen;

  /// Fetches and applies Remote Config. Never throws and gives up after a
  /// few seconds, so a slow network can't block the launch.
  Future<void> fetch() async {
    if (Firebase.apps.isEmpty) return;
    try {
      final rc = FirebaseRemoteConfig.instance;
      await rc.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 4),
          minimumFetchInterval: const Duration(hours: 1),
        ),
      );
      await rc.setDefaults({
        kitchenEnabledKey: true,
        kitchenPricesKey: '',
        kitchenUnlockLevelKey: KitchenCatalog.defaultUnlockLevel,
        adStartLevelKey: AdsConfig.interstitialStartLevel,
        adEveryNLevelsKey: AdsConfig.interstitialEveryNLevels,
        adMinSecondsKey: AdsConfig.interstitialMinSeconds,
      });
      try {
        await rc.fetchAndActivate().timeout(const Duration(seconds: 5));
      } on TimeoutException {
        // Keep the last activated values.
      }
      kitchen = KitchenCatalog.fromRemote(
        enabled: rc.getBool(kitchenEnabledKey),
        pricesJson: rc.getString(kitchenPricesKey),
        unlockLevel: rc.getInt(kitchenUnlockLevelKey),
      );
      // Ad pacing: bad values keep the safe local defaults.
      interstitialStartLevel = _inRange(
        rc.getInt(adStartLevelKey),
        1,
        300,
        AdsConfig.interstitialStartLevel,
      );
      interstitialEveryNLevels = _inRange(
        rc.getInt(adEveryNLevelsKey),
        2,
        20,
        AdsConfig.interstitialEveryNLevels,
      );
      interstitialMinSeconds = _inRange(
        rc.getInt(adMinSecondsKey),
        30,
        3600,
        AdsConfig.interstitialMinSeconds,
      );
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'remote_config_failed');
    }
  }

  static int _inRange(int v, int min, int max, int fallback) =>
      v >= min && v <= max ? v : fallback;

  /// Builds an [InterstitialPolicy] from current knobs.
  InterstitialPolicy get interstitialPolicy => InterstitialPolicy(
    startLevel: interstitialStartLevel,
    everyNLevels: interstitialEveryNLevels,
    minSeconds: interstitialMinSeconds,
  );
}

final remoteConfigProvider = Provider<RemoteConfigService>((_) {
  return RemoteConfigService();
});
