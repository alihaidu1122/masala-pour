/// Pure reward maths: coins for wins, daily streak, chapter chests, prices.
///
/// No Flutter or game imports so it is easy to unit-test and reuse.
abstract final class RewardRules {
  /// Coins for a first-time win with [stars] (1–3). [difficultyTier]:
  /// 0 = normal, 1 = hard, 2 = super hard.
  static int levelCoins({required int stars, required int difficultyTier}) {
    final base = switch (stars) {
      >= 3 => 10,
      2 => 7,
      _ => 5,
    };
    return base * (difficultyTier + 1);
  }

  /// Coins for replaying an already-completed level (kept small on purpose).
  static const int replayCoins = 2;

  /// Coins for winning today's Daily Challenge (first time each day) with
  /// no streak. See [dailyStreakCoins].
  static const int dailyChallengeCoins = 15;

  /// Daily Challenge coins by streak day (index 0 = day 1). The ladder
  /// repeats after day 7, so a full week averages about 22 coins a day.
  static const List<int> dailyStreakCoins = [15, 15, 20, 20, 25, 25, 40];

  /// Coins for a Daily Challenge win on [streakDay] (1-based, any length).
  static int dailyCoinsForStreak(int streakDay) {
    final i = ((streakDay < 1 ? 1 : streakDay) - 1) % dailyStreakCoins.length;
    return dailyStreakCoins[i];
  }

  /// Levels between route chests. The chest opens on every HARD level
  /// (each 5th), so beating the spike is what pays out.
  static const int routeChestEvery = 5;

  /// Coins in a route chest (first clear only).
  static const int routeChestCoins = 20;

  /// Step 1..[routeChestEvery] of campaign [levelId] on the chest bar.
  static int routeChestStep(int levelId) =>
      ((levelId - 1) % routeChestEvery) + 1;

  /// Coins for each day of the 7-day login streak (index 0 = day 1).
  static const List<int> loginRewards = [5, 10, 10, 15, 20, 25, 60];

  /// Coins in the chest for finishing chapter [chapterIndex] (0-based).
  static int chapterChestCoins(int chapterIndex) => 100 + 25 * chapterIndex;

  /// Price of one extra jar.
  static const int extraJarPrice = 250;

  /// Price of three more undos.
  static const int undoPackPrice = 60;

  /// Price of skipping a level.
  static const int skipPrice = 200;

  /// Price of five more pours when a HARD level's limit runs out.
  static const int extraPoursPrice = 40;

  /// Coins for one hint (the game makes the next correct pour).
  static const int hintPrice = 30;

  /// Coins for +30 seconds when the clock runs out on a timed level.
  static const int extraTimePrice = 40;

  /// Bonus for a customer order packed in time.
  static const int customerOrderCoins = 15;

  /// Coins for watching a "free coins" ad in the shop.
  static const int freeCoinsAd = 25;

  /// Login streak state for [today] given the last claim.
  ///
  /// Returns whether a reward can be claimed now and which streak day
  /// (1–7) it would be. Missing a day resets the streak to day 1.
  static ({bool canClaim, int day}) loginStatus({
    required DateTime today,
    required DateTime? lastClaim,
    required int lastDay,
  }) {
    final t = DateTime(today.year, today.month, today.day);
    if (lastClaim == null) return (canClaim: true, day: 1);
    final l = DateTime(lastClaim.year, lastClaim.month, lastClaim.day);
    final gap = t.difference(l).inDays;
    if (gap <= 0) return (canClaim: false, day: lastDay.clamp(1, 7));
    if (gap == 1) return (canClaim: true, day: lastDay >= 7 ? 1 : lastDay + 1);
    return (canClaim: true, day: 1);
  }
}
