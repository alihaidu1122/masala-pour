import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/analytics/analytics_service.dart';

void main() {
  test('AnalyticsService event helpers do not throw without Firebase', () {
    final a = AnalyticsService();
    expect(
      () {
        a.levelStart(1);
        a.levelComplete(level: 1, moves: 10, stars: 3, seconds: 12);
        a.levelRestart(1);
        a.undoUsed(source: 'button');
        a.extraJarUsed(source: 'ad');
        a.skipUsed(source: 'coins');
        a.rewardedOffer('undo');
        a.rewardedWatched('undo');
        a.rewardedFailed('undo', reason: 'test');
        a.coinsEarned(amount: 10, source: 'level_win');
        a.coinsSpent(amount: 5, sink: 'undo');
        a.dailyStart('2026-01-01');
        a.dailyComplete('2026-01-01');
        a.loginRewardClaimed(day: 1, amount: 20);
        a.chapterChestClaimed(chapter: 0, amount: 200);
        a.iapError('query');
      },
      returnsNormally,
    );
  });
}
