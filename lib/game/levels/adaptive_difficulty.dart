import 'dart:math';

import '../logic/board_state.dart';
import '../logic/rules.dart';
import '../solver/solver.dart';
import 'level.dart';

/// How well the player has been doing lately.
enum SkillTier {
  /// Restarting, getting stuck or using many helpers.
  struggling,

  /// Average play.
  steady,

  /// Usually near par with few undos.
  skilled,

  /// Consistently at or under par with no help.
  expert,
}

/// One finished (or abandoned) campaign attempt, used to rate skill.
class LevelResult {
  /// Creates a result.
  const LevelResult({
    required this.level,
    required this.par,
    required this.moves,
    this.undos = 0,
    this.restarts = 0,
    this.stuck = false,
    this.helpers = 0,
  });

  final int level;
  final int par;
  final int moves;

  /// Undos used in the winning attempt.
  final int undos;

  /// Restarts before the win.
  final int restarts;

  /// Whether the player got stuck or ran out of pours at least once.
  final bool stuck;

  /// Extra jars, extra pours or skips used.
  final int helpers;

  /// Performance from 0 (lots of help) to about 1.2 (well under par).
  double get score {
    final efficiency = par <= 0 || moves <= 0
        ? 0.6
        : (par / moves).clamp(0.0, 1.2);
    final penalty =
        undos * 0.04 +
        min(restarts, 4) * 0.12 +
        (stuck ? 0.15 : 0) +
        helpers * 0.25;
    return (efficiency - penalty).clamp(0.0, 1.2);
  }

  /// Compact JSON for local storage.
  Map<String, Object> toJson() => {
    'l': level,
    'p': par,
    'm': moves,
    'u': undos,
    'r': restarts,
    's': stuck ? 1 : 0,
    'h': helpers,
  };

  /// Reads [toJson] output; returns null when malformed.
  static LevelResult? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final l = raw['l'], p = raw['p'], m = raw['m'];
    if (l is! int || p is! int || m is! int) return null;
    int n(String k) => raw[k] is int ? raw[k] as int : 0;
    return LevelResult(
      level: l,
      par: p,
      moves: m,
      undos: n('u'),
      restarts: n('r'),
      stuck: n('s') == 1,
      helpers: n('h'),
    );
  }
}

/// Rolling rating of the player's recent levels.
class SkillProfile {
  /// Creates a profile from [recent] results (oldest first).
  const SkillProfile([this.recent = const []]);

  /// How many recent levels count.
  static const int window = 8;

  /// Results needed before the rating moves away from [SkillTier.steady].
  static const int minResults = 3;

  final List<LevelResult> recent;

  /// Weighted average score; newer levels count more.
  double get rating {
    if (recent.isEmpty) return 0.75;
    var sum = 0.0;
    var weights = 0.0;
    for (var i = 0; i < recent.length; i++) {
      final w = 1.0 + i * 0.35;
      sum += recent[i].score * w;
      weights += w;
    }
    return sum / weights;
  }

  /// Tier for [rating].
  SkillTier get tier {
    if (recent.length < minResults) return SkillTier.steady;
    final r = rating;
    if (r < 0.55) return SkillTier.struggling;
    if (r < 0.8) return SkillTier.steady;
    if (r < 0.95) return SkillTier.skilled;
    return SkillTier.expert;
  }

  /// A new profile with [result] added (keeps the last [window]).
  SkillProfile record(LevelResult result) {
    final next = [...recent, result];
    return SkillProfile(
      next.length > window ? next.sublist(next.length - window) : next,
    );
  }

  /// Storage form.
  List<Map<String, Object>> toJson() => [for (final r in recent) r.toJson()];

  /// Reads [toJson] output, skipping bad entries.
  static SkillProfile fromJson(Object? raw) {
    if (raw is! List) return const SkillProfile();
    final list = [for (final e in raw) ?LevelResult.fromJson(e)];
    return SkillProfile(
      list.length > window ? list.sublist(list.length - window) : list,
    );
  }
}

/// A customer's request: pack [wants] in that order within [patience] pours.
class CustomerOrder {
  /// Creates an order.
  const CustomerOrder({required this.wants, required this.patience});

  /// Colour ids, first to last.
  final List<int> wants;

  /// Pours before the customer walks away.
  final int patience;

  /// Bonus coins for a fulfilled order.
  static const int bonusCoins = 15;

  /// Order state after [poursUsed] pours with colours packed in [packed]
  /// (completion order, oldest first).
  OrderStatus statusFor({required List<int> packed, required int poursUsed}) {
    var next = 0;
    for (final c in packed) {
      if (next < wants.length && c == wants[next]) next++;
    }
    if (next >= wants.length) return OrderStatus.fulfilled;
    if (poursUsed >= patience) return OrderStatus.left;
    // A wanted colour packed out of order can't be fixed any more.
    for (final c in packed) {
      final idx = wants.indexOf(c);
      if (idx > next) return OrderStatus.left;
    }
    return OrderStatus.waiting;
  }
}

/// Where a [CustomerOrder] stands.
enum OrderStatus {
  /// Still waiting.
  waiting,

  /// Packed in time: bonus earned.
  fulfilled,

  /// Ran out of patience or got the wrong order.
  left,
}

/// A level adjusted to the player, with the rules for this attempt.
class LevelTuning {
  /// Creates a tuning.
  const LevelTuning({
    required this.level,
    required this.tier,
    required this.freeUndos,
    this.pourLimit,
    this.timeLimit,
    this.spareJar = false,
    this.order,
  });

  /// Level to play (hidden layers or a spare jar may differ from the base).
  final Level level;

  /// Player tier the tuning was made for.
  final SkillTier tier;

  /// Undos included for free.
  final int freeUndos;

  /// Max pours on HARD levels, or null for unlimited.
  final int? pourLimit;

  /// Seconds to finish a timed level, or null for no clock.
  final int? timeLimit;

  /// Whether a spare empty jar was added to help after repeated tries.
  final bool spareJar;

  /// Customer order on this level, if any.
  final CustomerOrder? order;

  /// Plain tuning: no changes (Daily Challenge, tutorials).
  factory LevelTuning.plain(Level level) =>
      LevelTuning(level: level, tier: SkillTier.steady, freeUndos: 2);

  /// The same tuning with every layer showing (Mystery layers off).
  LevelTuning withoutHidden() => LevelTuning(
    level: level.hasHidden ? level.copyWith(hidden: const []) : level,
    tier: tier,
    freeUndos: freeUndos,
    pourLimit: pourLimit,
    timeLimit: timeLimit,
    spareJar: spareJar,
    order: order,
  );

  /// The same tuning without a clock (Timed levels off).
  LevelTuning withoutTimer() => LevelTuning(
    level: level,
    tier: tier,
    freeUndos: freeUndos,
    pourLimit: pourLimit,
    spareJar: spareJar,
    order: order,
  );
}

/// Adjusts campaign levels to the player within their planned difficulty.
///
/// HARD stays hard: the board itself never changes except for hidden layers
/// and, after several failed tries, one spare jar.
abstract final class AdaptiveDifficulty {
  /// First level where customer orders appear.
  static const int ordersFrom = 12;

  /// First level with a pour limit (HARD levels only).
  static const int pourLimitFrom = 10;

  /// Level where hidden layers are taught; adjustments start after it.
  static const int hiddenFrom = 22;

  /// First level that can be timed.
  static const int timedFrom = 14;

  /// Seconds offered when the clock runs out.
  static const int extraSeconds = 30;

  /// Extra pours offered when the limit runs out.
  static const int extraPours = 5;

  /// Tunes [base] for [tier] on try number [attempts] + 1.
  static LevelTuning tune(
    Level base, {
    required SkillTier tier,
    int attempts = 0,
    Solver solver = const Solver(nodeLimit: 60000),
  }) {
    if (base.id <= 5) return LevelTuning.plain(base);
    final hard = base.difficulty != LevelDifficulty.normal;
    final breather = base.id > 10 && base.id % 5 == 1;

    var level = _withHidden(
      base,
      _hiddenFor(base, tier, attempts, hard, breather),
    );

    final spare =
        (attempts >= 3 && tier != SkillTier.expert) ||
        (attempts >= 2 && tier == SkillTier.struggling);
    if (spare) level = _withSpareJar(level);

    int? limit;
    if (hard && base.id >= pourLimitFrom && base.par > 0) {
      final factor = switch (tier) {
        SkillTier.expert => 1.3,
        SkillTier.skilled => 1.4,
        SkillTier.steady => 1.6,
        SkillTier.struggling => 1.8,
      };
      final mystery = level.hasHidden ? 0.15 : 0.0;
      limit = (base.par * (factor + mystery)).ceil() + min(attempts, 4) * 2;
    }

    CustomerOrder? order;
    if (!hard &&
        base.id >= ordersFrom &&
        base.id % 3 == 0 &&
        base.intro == null) {
      order = orderFor(level, tier, solver: solver);
    }

    return LevelTuning(
      level: level,
      tier: tier,
      freeUndos: tier == SkillTier.struggling ? 3 : 2,
      pourLimit: limit,
      timeLimit: order == null ? timeLimitFor(level, tier, attempts) : null,
      spareJar: spare,
      order: order,
    );
  }

  /// Whether level [id] of [difficulty] is a timed level: every 4th normal
  /// level from [timedFrom], skipping customer-order levels (every 3rd).
  /// Used by the map too, so it only looks at the number and difficulty.
  static bool isTimedId(int id, LevelDifficulty difficulty) =>
      id >= timedFrom &&
      id % 4 == 2 &&
      id % 3 != 0 &&
      difficulty == LevelDifficulty.normal;

  /// Whether [base] is played against the clock (never with a pour limit,
  /// order or mechanic intro).
  static bool isTimedLevel(Level base) =>
      isTimedId(base.id, base.difficulty) && base.intro == null && base.par > 0;

  /// Seconds for a timed level: a few seconds per par pour for the player's
  /// tier, a head start, and more time on each retry. Rounded to 5 s.
  static int? timeLimitFor(Level level, SkillTier tier, int attempts) {
    if (!isTimedLevel(level)) return null;
    final perPour = switch (tier) {
      SkillTier.expert => 3.5,
      SkillTier.skilled => 4.5,
      SkillTier.steady => 5.5,
      SkillTier.struggling => 7.0,
    };
    final mystery = level.hasHidden ? 1.15 : 1.0;
    final raw = level.par * perPour * mystery + 15 + min(attempts, 4) * 10;
    return ((raw / 5).ceil() * 5).clamp(30, 300);
  }

  static _Hidden _hiddenFor(
    Level base,
    SkillTier tier,
    int attempts,
    bool hard,
    bool breather,
  ) {
    final now = !base.hasHidden
        ? _Hidden.none
        : (base.hidden.any((h) => h > 0) && _keepsOne(base))
        ? _Hidden.all
        : _Hidden.some;
    if (base.id < hiddenFrom || base.intro != null) return now;
    switch (tier) {
      case SkillTier.expert:
        if (base.hasLocks) return now;
        if (now == _Hidden.none && !breather) return _Hidden.some;
        if (now == _Hidden.some && hard) return _Hidden.all;
        return now;
      case SkillTier.skilled:
        if (base.hasLocks) return now;
        if (now == _Hidden.none && (hard || base.id % 3 == 1)) {
          return _Hidden.some;
        }
        return now;
      case SkillTier.steady:
        return attempts >= 3 && now == _Hidden.all ? _Hidden.some : now;
      case SkillTier.struggling:
        if (now == _Hidden.all) return _Hidden.some;
        if (now == _Hidden.some && attempts >= 2) return _Hidden.none;
        return now;
    }
  }

  /// Whether every full jar shows only its top layer (HiddenMode.all).
  static bool _keepsOne(Level level) {
    for (var i = 0; i < level.jars.length; i++) {
      final n = level.jars[i].length;
      if (n >= 2 && level.hiddenAt(i) > 0) return level.hiddenAt(i) >= n - 1;
    }
    return false;
  }

  static Level _withHidden(Level level, _Hidden mode) {
    final keep = switch (mode) {
      _Hidden.none => -1,
      _Hidden.some => 2,
      _Hidden.all => 1,
    };
    final hidden = keep < 0
        ? const <int>[]
        : [for (final jar in level.jars) max(0, jar.length - keep)];
    if (_same(hidden, level)) return level;
    return Level(
      id: level.id,
      capacity: level.capacity,
      jars: level.jars,
      par: level.par,
      difficulty: level.difficulty,
      hidden: hidden,
      locks: level.locks,
      intro: level.intro,
    );
  }

  static bool _same(List<int> hidden, Level level) {
    for (var i = 0; i < level.jars.length; i++) {
      final h = i < hidden.length ? hidden[i] : 0;
      if (h != level.hiddenAt(i)) return false;
    }
    return true;
  }

  static Level _withSpareJar(Level level) => Level(
    id: level.id,
    capacity: level.capacity,
    jars: [...level.jars, const []],
    par: level.par,
    difficulty: level.difficulty,
    hidden: level.hasHidden ? [...level.hidden, 0] : const [],
    locks: level.hasLocks ? [...level.locks, -1] : const [],
    intro: level.intro,
  );

  /// Picks two colours a known solution packs one after the other, with
  /// patience tied to that solution so the order is always possible.
  static CustomerOrder? orderFor(
    Level level,
    SkillTier tier, {
    Solver solver = const Solver(nodeLimit: 60000),
  }) {
    final start = level.toBoardState();
    final result = solver.solveFast(start);
    if (!result.solved || result.moves.isEmpty) return null;
    const rules = Rules();
    var board = start;
    final completed = <int>[];
    final at = <int>[];
    for (var i = 0; i < result.moves.length; i++) {
      final m = result.moves[i];
      board = rules.applyPour(board, m.from, m.to).board;
      for (final c in _complete(board)) {
        if (!completed.contains(c)) {
          completed.add(c);
          at.add(i + 1);
        }
      }
    }
    if (completed.length < 3) return null;
    // Vary which pair is asked for, but keep it in the first half or so.
    final pick = level.id % min<int>(3, completed.length - 1);
    final first = completed[pick];
    final second = completed[pick + 1];
    final slack = switch (tier) {
      SkillTier.expert => 2,
      SkillTier.skilled => 4,
      SkillTier.steady => 6,
      SkillTier.struggling => 9,
    };
    final pours = at[pick + 1];
    return CustomerOrder(
      wants: [first, second],
      patience: pours + slack + (pours * 0.25).ceil(),
    );
  }

  static Iterable<int> _complete(BoardState board) sync* {
    for (final jar in board.jars) {
      if (jar.isComplete) yield jar.layers.first;
    }
  }
}

enum _Hidden { none, some, all }
