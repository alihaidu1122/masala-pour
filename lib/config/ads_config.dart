import 'package:flutter/foundation.dart';

/// Which production rewarded inventory a placement uses.
enum RewardedAdKind {
  /// Shop "Free coins" video.
  coins,

  /// In-level helpers (undo pack, +1 jar, skip) — the game's hint benefits.
  hint,
}

/// Ad unit IDs and default frequency knobs.
///
/// Debug / profile builds always use Google's official test rewarded unit.
/// Release builds use the production coins / hint units.
class AdsConfig {
  AdsConfig._();

  /// Production AdMob **app** id (Android).
  static const String androidAppId = 'ca-app-pub-3057737353829307~4829420651';

  /// Google sample AdMob app id (Android) — debug tooling only.
  static const String androidTestAppId =
      'ca-app-pub-3940256099942544~3347511713';

  /// Between-level (interstitial) ads, shown only after a win. They stay off
  /// until a real AdMob interstitial unit ID replaces the placeholder below.
  static bool get interstitialsEnabled =>
      !releaseInterstitialAdUnitId.contains('XXXX');

  /// No interstitial ads before this level (1-based).
  static const int interstitialStartLevel = 10;

  /// Show at most one interstitial every N completed levels.
  static const int interstitialEveryNLevels = 2;

  /// Minimum seconds between interstitials.
  static const int interstitialMinSeconds = 90;

  /// Free undos granted at the start of each level (also Remote Config).
  static const int freeUndosPerLevel = 2;

  // --- Google official Android test unit IDs ---
  // https://developers.google.com/admob/android/test-ads
  static const String testInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String testRewardedAdUnitId =
      'ca-app-pub-3940256099942544/5224354917';

  // --- Production unit IDs (Android) ---
  static const String releaseInterstitialAdUnitId =
      'ca-app-pub-XXXX/INTERSTITIAL';
  static const String releaseRewardedCoinsAdUnitId =
      'ca-app-pub-3057737353829307/3054525745';
  static const String releaseRewardedHintAdUnitId =
      'ca-app-pub-3057737353829307/8134240846';

  /// Interstitial unit for the current build mode.
  static String get interstitialAdUnitId =>
      kReleaseMode ? releaseInterstitialAdUnitId : testInterstitialAdUnitId;

  /// Rewarded unit for [kind] in the current build mode.
  ///
  /// Non-release builds always use the official test rewarded unit so
  /// internal / closed testing does not burn production inventory.
  static String rewardedAdUnitIdFor(RewardedAdKind kind) {
    if (!kReleaseMode) return testRewardedAdUnitId;
    return switch (kind) {
      RewardedAdKind.coins => releaseRewardedCoinsAdUnitId,
      RewardedAdKind.hint => releaseRewardedHintAdUnitId,
    };
  }

  /// IAP product id for remove-ads (Play Console).
  static const String removeAdsProductId = 'remove_ads';
}
