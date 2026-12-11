import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';

import '../monitoring/error_reporter.dart';
import '../storage/save_service.dart';

/// When to ask players to rate the game, and how to open the store sheet.
///
/// We first show our own "Enjoying Masala Pour?" card, and only open the
/// store's rating sheet for players who say yes. The stores limit how often
/// their sheet appears, so we save it for happy players.
class RatingService {
  RatingService._();
  static final RatingService instance = RatingService._();

  /// The App Store id (digits only), once the iOS app is live. Needed to open
  /// the store page from Settings on iOS; Android uses the package name.
  static const String? appStoreId = null;

  /// Most times we show our own card before giving up.
  static const int maxAsks = 4;

  /// Levels after which to ask: 15, 40, 75, then 175, 275, ... These stay
  /// clear of the "save your progress" levels (10, 25, 50, 100, ...).
  static bool isAskLevel(int level) =>
      level == 15 || level == 40 || (level >= 75 && level % 100 == 75);

  /// Whether to show the card after winning [level] with [stars].
  static bool shouldAsk({
    required int level,
    required int stars,
    required bool rated,
    required Set<int> asked,
  }) =>
      !rated &&
      stars >= 2 &&
      asked.length < maxAsks &&
      isAskLevel(level) &&
      !asked.contains(level);

  bool shouldAskAfter(int level, int stars) {
    final save = SaveService.instance;
    return shouldAsk(
      level: level,
      stars: stars,
      rated: save.hasRated,
      asked: save.ratePromptLevels,
    );
  }

  /// Opens the store's in-app rating sheet, or the store page if the sheet
  /// is not available. Marks the player as rated so we stop asking.
  Future<void> rate() async {
    await SaveService.instance.markRated();
    if (kIsWeb) return;
    final review = InAppReview.instance;
    try {
      if (await review.isAvailable()) {
        await review.requestReview();
      } else {
        await openStorePage();
      }
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, reason: 'rate_failed');
    }
  }

  /// Opens the game's store page (Settings → Rate us).
  Future<void> openStorePage() async {
    if (kIsWeb) return;
    final review = InAppReview.instance;
    try {
      if (appStoreId == null && defaultTargetPlatform == TargetPlatform.iOS) {
        // No App Store id yet: the in-app sheet is the only option.
        await review.requestReview();
      } else {
        await review.openStoreListing(appStoreId: appStoreId);
      }
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, reason: 'store_page_failed');
    }
  }
}
