import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../firebase/firebase_bootstrap.dart';
import '../monitoring/error_reporter.dart';

/// Typed analytics events for product insights.
///
/// Sends to Firebase Analytics when Firebase is ready; always mirrors to
/// debugPrint in debug/profile for local verification.
/// Must not import `lib/game/`.
class AnalyticsService {
  /// Creates an analytics service.
  AnalyticsService({FirebaseAnalytics? analytics}) : _injected = analytics;

  final FirebaseAnalytics? _injected;
  FirebaseAnalytics? _analytics;

  FirebaseAnalytics? get _fa {
    if (_injected != null) return _injected;
    if (_analytics != null) return _analytics;
    if (!FirebaseBootstrap.isReady) return null;
    try {
      return _analytics ??= FirebaseAnalytics.instance;
    } catch (_) {
      return null;
    }
  }

  Future<void> _log(
    String name, [
    Map<String, Object?> params = const {},
  ]) async {
    final cleaned = <String, Object>{
      for (final e in params.entries)
        if (e.value != null) e.key: e.value as Object,
    };
    debugPrint('analytics:$name $cleaned');
    final fa = _fa;
    if (fa == null) return;
    try {
      await fa.logEvent(
        name: name,
        parameters: cleaned.isEmpty ? null : cleaned,
      );
    } catch (e, st) {
      ErrorReporter.recordNonFatal(
        e,
        st,
        reason: 'analytics_log_failed',
        context: {'event': name},
      );
    }
  }

  /// Sets the current screen name (Firebase + Crashlytics context).
  Future<void> setScreen(String screenName) async {
    await ErrorReporter.setScreen(screenName);
    final fa = _fa;
    if (fa == null) return;
    try {
      await fa.logScreenView(screenName: screenName);
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'analytics_screen_failed');
    }
  }

  void levelStart(int level, {bool isDaily = false}) {
    ErrorReporter.setLevel(level);
    _log('level_start', {'level': level, 'is_daily': isDaily ? 1 : 0});
  }

  void levelComplete({
    required int level,
    required int moves,
    required int stars,
    required int seconds,
    bool isDaily = false,
  }) {
    _log('level_complete', {
      'level': level,
      'moves': moves,
      'stars': stars,
      'seconds': seconds,
      'is_daily': isDaily ? 1 : 0,
    });
    // Firebase recommended progress event.
    _log('level_up', {
      'level': level,
      'character': isDaily ? 'daily' : 'campaign',
    });
  }

  /// The player's adaptive-difficulty tier changed or was re-rated.
  void skillUpdate({required String tier, required double rating}) =>
      _log('skill_update', {'tier': tier, 'rating': (rating * 100).round()});

  void levelRestart(int level) => _log('level_restart', {'level': level});

  void levelStuck(int level) => _log('level_stuck', {'level': level});

  void undoUsed({String source = 'button'}) =>
      _log('helper_used', {'helper': 'undo', 'source': source});

  void extraJarUsed({String source = 'ad'}) =>
      _log('helper_used', {'helper': 'extra_jar', 'source': source});

  void skipUsed({String source = 'ad'}) =>
      _log('helper_used', {'helper': 'skip', 'source': source});

  void rewardedOffer(String placement) =>
      _log('rewarded_offer', {'placement': placement});

  void rewardedWatched(String placement) =>
      _log('rewarded_watched', {'placement': placement});

  void rewardedFailed(String placement, {String? reason}) =>
      _log('rewarded_failed', {'placement': placement, 'reason': ?reason});

  void interstitialShown() => _log('interstitial_shown');

  void ratePrompt({required int level, required bool accepted}) =>
      _log('rate_prompt', {'level': level, 'accepted': accepted ? 1 : 0});

  void removeAdsPurchased() => _log('remove_ads_purchased');

  void tutorialComplete() => _log('tutorial_complete');

  void dailyStart(String dateKey) => _log('daily_start', {'date': dateKey});

  void dailyComplete(String dateKey) =>
      _log('daily_complete', {'date': dateKey});

  void coinsEarned({required int amount, required String source}) {
    if (amount <= 0) return;
    _log('earn_virtual_currency', {
      'virtual_currency_name': 'coins',
      'value': amount,
      'source': source,
    });
  }

  void coinsSpent({required int amount, required String sink}) {
    if (amount <= 0) return;
    _log('spend_virtual_currency', {
      'virtual_currency_name': 'coins',
      'value': amount,
      'item_name': sink,
    });
  }

  void loginRewardClaimed({required int day, required int amount}) =>
      _log('login_reward', {'day': day, 'amount': amount});

  void chapterChestClaimed({required int chapter, required int amount}) =>
      _log('chapter_chest', {'chapter': chapter, 'amount': amount});

  void iapError(String code) => _log('iap_error', {'code': code});

  void notificationPermission(bool granted) =>
      _log('notification_permission', {'granted': granted ? 1 : 0});

  void notificationOpen(String kind) =>
      _log('notification_open', {'kind': kind});

  /// The player left a level part-way (drop-off point).
  void levelQuit({
    required int level,
    required int moves,
    required int seconds,
    bool isDaily = false,
  }) => _log('level_quit', {
    'level': level,
    'moves': moves,
    'seconds': seconds,
    'is_daily': isDaily ? 1 : 0,
  });

  /// Dadi's Kitchen funnel.
  void kitchenOpen({required int cooked}) =>
      _log('kitchen_open', {'cooked': cooked});

  void kitchenBuy({required String ingredient, required int price}) {
    _log('kitchen_buy', {'ingredient': ingredient, 'price': price});
    coinsSpent(amount: price, sink: 'kitchen_$ingredient');
  }

  void kitchenCook(String recipe) => _log('kitchen_cook', {'recipe': recipe});

  /// Moti's daily treat.
  void motiFed({required int streak}) => _log('moti_fed', {'streak': streak});

  /// A milestone crate was opened.
  void crateOpened({required int level, required String reward}) =>
      _log('crate_open', {'level': level, 'reward': reward});

  /// The player picked a jar style from the collection.
  void jarChosen(String style) => _log('jar_chosen', {'style': style});
}

final analyticsServiceProvider = Provider<AnalyticsService>(
  (_) => AnalyticsService(),
);
