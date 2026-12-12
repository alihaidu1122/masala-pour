/// Moti's Milestone Crates: fixed, never random.
///
/// Each crate sits on a known level and always holds the same jar style, so
/// players know *where* the next crate is, while *what's inside* stays a
/// surprise until it opens. Crates are cosmetic only: no coins, no boosters.
/// Must not import `lib/game/` (jars are referred to by chapter-style index).
abstract final class MilestoneCrates {
  /// Crate level → index into the chapter jar styles (0 is the starter
  /// Clear Glass jar, owned by everyone).
  static const Map<int, int> rewards = {
    10: 1,
    25: 2,
    50: 3,
    75: 4,
    100: 5,
    125: 6,
    150: 7,
    175: 8,
    200: 9,
    225: 10,
    250: 11,
  };

  /// Crate levels in order.
  static final List<int> levels = rewards.keys.toList()..sort();

  /// Whether [level] has a crate.
  static bool isCrateLevel(int level) => rewards.containsKey(level);

  /// Crates earned (their level is completed) but not opened yet.
  static List<int> pending({
    required int levelsCompleted,
    required Set<int> opened,
  }) => [
    for (final l in levels)
      if (l <= levelsCompleted && !opened.contains(l)) l,
  ];

  /// The next crate still ahead of the player, or null when all are earned.
  static int? next(int levelsCompleted) {
    for (final l in levels) {
      if (l > levelsCompleted) return l;
    }
    return null;
  }

  /// Jar style indexes the player owns: the starter jar plus every opened
  /// crate's jar.
  static Set<int> ownedJars(Set<int> opened) => {
    0,
    for (final l in opened)
      if (rewards[l] != null) rewards[l]!,
  };

  /// The crate level that unlocks jar [index], or null for the starter jar.
  static int? crateFor(int index) {
    for (final e in rewards.entries) {
      if (e.value == index) return e.key;
    }
    return null;
  }
}
