import '../../config/game_config.dart';

/// One page of the Spice Book: a spice, where it is from and when the
/// player first meets it on the Spice Route.
class SpiceEntry {
  /// Creates an entry.
  const SpiceEntry({
    required this.colorId,
    required this.unlockLevel,
    required this.origin,
    required this.fact,
  });

  /// Spice colour id (see [GameConfig.spiceById]).
  final int colorId;

  /// First campaign level that uses this spice.
  final int unlockLevel;

  /// Short place of origin.
  final String origin;

  /// One-line fact shown on the card.
  final String fact;

  /// Display name.
  String get name => GameConfig.spiceById(colorId).name;
}

/// Spice Book contents and discovery rules.
abstract final class SpiceBook {
  /// Every spice, in the order the player meets them. Unlock levels match
  /// the first level each colour appears in `levels_001_300.json`.
  static const List<SpiceEntry> entries = [
    SpiceEntry(
      colorId: 0,
      unlockLevel: 1,
      origin: 'South Asia',
      fact: 'Gives curry its golden colour and has been used for 4,000 years.',
    ),
    SpiceEntry(
      colorId: 1,
      unlockLevel: 2,
      origin: 'The Americas',
      fact: 'Arrived in Indian kitchens in the 1500s and never left.',
    ),
    SpiceEntry(
      colorId: 2,
      unlockLevel: 4,
      origin: 'Western Ghats',
      fact: 'Called the queen of spices; each pod holds tiny sticky seeds.',
    ),
    SpiceEntry(
      colorId: 3,
      unlockLevel: 9,
      origin: 'Kashmir & Persia',
      fact: 'Each thread is hand-picked from a crocus flower.',
    ),
    SpiceEntry(
      colorId: 4,
      unlockLevel: 10,
      origin: 'Persia',
      fact: 'Dried petals scent sweets, rice and cooling drinks.',
    ),
    SpiceEntry(
      colorId: 5,
      unlockLevel: 15,
      origin: 'Southeast Asia',
      fact: 'Brews blue tea that turns purple with a squeeze of lemon.',
    ),
    SpiceEntry(
      colorId: 6,
      unlockLevel: 25,
      origin: 'Mediterranean',
      fact: 'The fresh lift in chutneys, raita and street-side tea.',
    ),
    SpiceEntry(
      colorId: 7,
      unlockLevel: 40,
      origin: 'Provence',
      fact: 'A floral bud used sparingly in baking and spice blends.',
    ),
    SpiceEntry(
      colorId: 8,
      unlockLevel: 60,
      origin: 'Sri Lanka',
      fact: 'The inner bark of a tree, rolled into quills as it dries.',
    ),
    SpiceEntry(
      colorId: 9,
      unlockLevel: 90,
      origin: 'Himalayas & sea',
      fact: 'Once so valuable it was used to pay wages.',
    ),
  ];

  /// Whether the player has met [entry], given their current level.
  static bool isFound(SpiceEntry entry, int currentLevel) =>
      currentLevel >= entry.unlockLevel;

  /// Number of spices found at [currentLevel].
  static int foundCount(int currentLevel) =>
      entries.where((e) => isFound(e, currentLevel)).length;

  /// The spice first met on [levelId], if any (for a "new spice" moment).
  static SpiceEntry? newAt(int levelId) {
    for (final e in entries) {
      if (e.unlockLevel == levelId) return e;
    }
    return null;
  }

  /// The next spice still to find after [currentLevel], if any.
  static SpiceEntry? nextAfter(int currentLevel) {
    for (final e in entries) {
      if (!isFound(e, currentLevel)) return e;
    }
    return null;
  }
}
