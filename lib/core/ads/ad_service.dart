import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../config/ads_config.dart';
import '../monitoring/error_reporter.dart';
import '../storage/save_service.dart';
import 'consent_service.dart';
import 'interstitial_policy.dart';

/// Placement ids for rewarded ads (analytics + UI messaging).
///
/// Coins → [RewardedAdKind.coins]. Helpers → [RewardedAdKind.hint].
abstract final class RewardedPlacement {
  static const String undo = 'undo';
  static const String extraJar = 'extra_jar';
  static const String skip = 'skip';
  static const String freeCoins = 'free_coins';
  static const String extraPours = 'extra_pours';
  static const String doubleCoins = 'double_coins';
  static const String hint = 'hint';
  static const String extraTime = 'extra_time';

  /// Maps a UI placement to AdMob inventory.
  static RewardedAdKind kindFor(String placement) {
    if (placement == freeCoins || placement == doubleCoins) {
      return RewardedAdKind.coins;
    }
    return RewardedAdKind.hint;
  }
}

/// Loads and shows rewarded / interstitial ads via AdMob.
///
/// Must not import `lib/game/`.
class AdService {
  /// Creates an ad service.
  AdService({ConsentService? consent, InterstitialPolicy? policy})
    : _consent = consent ?? ConsentService(),
      _policy = policy ?? const InterstitialPolicy();

  final ConsentService _consent;
  final InterstitialPolicy _policy;

  final Map<RewardedAdKind, RewardedAd?> _rewarded = {
    RewardedAdKind.coins: null,
    RewardedAdKind.hint: null,
  };
  final Map<RewardedAdKind, Future<void>?> _loading = {
    RewardedAdKind.coins: null,
    RewardedAdKind.hint: null,
  };
  final Set<RewardedAdKind> _showing = {};

  InterstitialAd? _interstitial;
  bool _initialized = false;
  bool _disposed = false;

  int _levelsSinceInterstitial = 0;
  DateTime? _lastInterstitialAt;

  ConsentService get consent => _consent;

  /// True while any rewarded fullscreen is on screen.
  bool get isShowingRewarded => _showing.isNotEmpty;

  bool _muted = !SaveServiceSound.soundOn;

  /// Mutes ad audio (follows the game's sound setting).
  Future<void> setMuted(bool muted) async {
    _muted = muted;
    if (!_initialized || _disposed) return;
    try {
      await MobileAds.instance.setAppMuted(muted);
      await MobileAds.instance.setAppVolume(muted ? 0 : 1);
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'ads_mute_failed');
    }
  }

  /// Initializes Mobile Ads after consent, then preloads rewarded inventory.
  Future<void> initialize() async {
    if (_initialized || _disposed) return;
    try {
      await _consent.gatherConsent();
      if (_disposed) return;
      await MobileAds.instance.initialize();
      // 13+ audience: teen treatment; keep ads PG-rated.
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(
          maxAdContentRating: MaxAdContentRating.pg,
          ageRestrictedTreatment: AgeRestrictedTreatment.teen,
        ),
      );
      _initialized = true;
      await setMuted(_muted);
      await Future.wait([
        _loadRewarded(RewardedAdKind.coins),
        _loadRewarded(RewardedAdKind.hint),
        if (AdsConfig.interstitialsEnabled) _loadInterstitial(),
      ]);
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'ads_init_failed');
    }
  }

  Future<void> _loadRewarded(RewardedAdKind kind) async {
    if (_disposed || !_initialized) return;
    if (_rewarded[kind] != null) return;
    final inFlight = _loading[kind];
    if (inFlight != null) return inFlight;

    final completer = Completer<void>();
    _loading[kind] = completer.future;

    try {
      await RewardedAd.load(
        adUnitId: AdsConfig.rewardedAdUnitIdFor(kind),
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            if (_disposed) {
              ad.dispose();
            } else {
              _rewarded[kind] = ad;
            }
            if (!completer.isCompleted) completer.complete();
          },
          onAdFailedToLoad: (error) {
            ErrorReporter.recordNonFatal(
              Exception(error.message),
              StackTrace.current,
              reason: 'rewarded_load_failed',
              context: {
                'kind': kind.name,
                'code': error.code,
                'unit': AdsConfig.rewardedAdUnitIdFor(kind),
              },
            );
            _rewarded[kind] = null;
            if (!completer.isCompleted) completer.complete();
          },
        ),
      );
    } catch (e, st) {
      ErrorReporter.recordNonFatal(
        e,
        st,
        reason: 'rewarded_load_threw',
        context: {'kind': kind.name},
      );
      if (!completer.isCompleted) completer.complete();
    }

    await completer.future;
    _loading[kind] = null;
  }

  Future<void> _loadInterstitial() async {
    final completer = Completer<void>();
    await InterstitialAd.load(
      adUnitId: AdsConfig.interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitial = ad;
          if (!completer.isCompleted) completer.complete();
        },
        onAdFailedToLoad: (error) {
          debugPrint('Interstitial load failed: ${error.message}');
          _interstitial = null;
          if (!completer.isCompleted) completer.complete();
        },
      ),
    );
    return completer.future;
  }

  /// Starts loading a rewarded video for [placement] if none is ready.
  Future<void> preloadRewarded([String? placement]) async {
    if (!_initialized || _disposed) return;
    if (placement == null) {
      await Future.wait([
        _loadRewarded(RewardedAdKind.coins),
        _loadRewarded(RewardedAdKind.hint),
      ]);
      return;
    }
    await _loadRewarded(RewardedPlacement.kindFor(placement));
  }

  /// Whether a rewarded video for [placement] is loaded and ready.
  bool isRewardedReady([String? placement]) {
    if (placement == null) {
      return _rewarded.values.any((ad) => ad != null);
    }
    return _rewarded[RewardedPlacement.kindFor(placement)] != null;
  }

  /// Shows a rewarded ad. Returns true only if the user earned the reward.
  ///
  /// Never auto-shows — callers must invoke this after an explicit player tap.
  /// Safe against repeated taps while a fullscreen is already open.
  Future<bool> showRewarded(String placement) async {
    if (_disposed) return false;
    if (!_initialized) await initialize();
    if (_disposed) return false;

    final kind = RewardedPlacement.kindFor(placement);
    if (_showing.contains(kind) || _showing.isNotEmpty) {
      return false;
    }

    var ad = _rewarded[kind];
    if (ad == null) {
      await _loadRewarded(kind);
      ad = _rewarded[kind];
      if (ad == null) return false;
    }

    // Detach from the ready slot before show so a second tap cannot reuse it.
    _rewarded[kind] = null;
    _showing.add(kind);

    final completer = Completer<bool>();
    var earned = false;
    var rewardHandled = false;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (shown) {
        shown.dispose();
        _showing.remove(kind);
        unawaited(_loadRewarded(kind));
        if (!completer.isCompleted) completer.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (shown, error) {
        ErrorReporter.recordNonFatal(
          Exception(error.message),
          StackTrace.current,
          reason: 'rewarded_show_failed',
          context: {
            'placement': placement,
            'kind': kind.name,
            'code': error.code,
          },
        );
        shown.dispose();
        _showing.remove(kind);
        unawaited(_loadRewarded(kind));
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    try {
      ad.show(
        onUserEarnedReward: (_, reward) {
          // AdMob may fire more than once in edge cases — grant only once.
          if (rewardHandled) return;
          rewardHandled = true;
          earned = true;
        },
      );
    } catch (e, st) {
      ErrorReporter.recordNonFatal(
        e,
        st,
        reason: 'rewarded_show_threw',
        context: {'placement': placement, 'kind': kind.name},
      );
      _showing.remove(kind);
      try {
        ad.dispose();
      } catch (_) {}
      unawaited(_loadRewarded(kind));
      if (!completer.isCompleted) completer.complete(false);
    }

    return completer.future;
  }

  /// Records a level completion toward interstitial frequency.
  void onLevelCompleted() {
    _levelsSinceInterstitial++;
  }

  /// Shows an interstitial on win→next if policy allows.
  /// Returns true if an ad was shown.
  Future<bool> maybeShowInterstitialAfterWin({
    required int completedLevelId,
  }) async {
    if (!AdsConfig.interstitialsEnabled) return false;
    final adsRemoved = SaveService.instance.adsRemoved;
    final elapsed = _lastInterstitialAt == null
        ? null
        : DateTime.now().difference(_lastInterstitialAt!);

    final allowed = _policy.canShow(
      completedLevelId: completedLevelId,
      levelsCompletedSinceLastAd: _levelsSinceInterstitial,
      adsRemoved: adsRemoved,
      secondsSinceLastAd: elapsed,
    );
    if (!allowed) return false;

    final ad = _interstitial;
    if (ad == null) {
      unawaited(_loadInterstitial());
      return false;
    }

    final completer = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitial = null;
        unawaited(_loadInterstitial());
        if (!completer.isCompleted) completer.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _interstitial = null;
        unawaited(_loadInterstitial());
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    await ad.show();
    _levelsSinceInterstitial = 0;
    _lastInterstitialAt = DateTime.now();
    return completer.future;
  }

  /// Releases loaded ads. Safe to call multiple times.
  void dispose() {
    _disposed = true;
    for (final kind in RewardedAdKind.values) {
      _rewarded[kind]?.dispose();
      _rewarded[kind] = null;
      _loading[kind] = null;
    }
    _interstitial?.dispose();
    _interstitial = null;
    _showing.clear();
  }
}

/// App-wide [AdService]. Prefer overriding in [main] after [AdService.initialize].
final adServiceProvider = Provider<AdService>((ref) => AdService());

/// Reads the saved sound flag without depending on the settings layer.
abstract final class SaveServiceSound {
  static bool get soundOn {
    try {
      return SaveService.instance.loadSettings().soundOn;
    } catch (_) {
      return true;
    }
  }
}
