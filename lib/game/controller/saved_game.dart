import '../levels/adaptive_difficulty.dart';
import '../logic/board_state.dart';
import '../logic/jar.dart';

/// An in-progress level the player left (home, back, app killed) so it can
/// be resumed exactly where it was, undo history included.
///
/// Pure Dart — serialised to JSON by `SaveService`.
class SavedGame {
  /// Creates a snapshot.
  const SavedGame({
    required this.key,
    required this.history,
    required this.moveCount,
    required this.undosLeft,
    required this.extraJarAdded,
    required this.hidden,
    this.pourLimit,
    this.timeLimit,
    this.secondsLeft,
    this.poursUsed = 0,
    this.order,
    this.packed = const [],
    this.orderStatus = OrderStatus.waiting,
  });

  /// Identifies the level: [campaignKey] or [dailyKey].
  final String key;

  /// Boards from the level start to the current board (last), so undo keeps
  /// working after a resume. Never empty.
  final List<BoardState> history;

  final int moveCount;
  final int undosLeft;
  final bool extraJarAdded;

  /// Hidden ("?") layers per jar.
  final List<int> hidden;

  /// Current board.
  /// Pour limit for this attempt, if any.
  final int? pourLimit;

  /// Clock on a timed level, and the seconds that were left.
  final int? timeLimit;
  final int? secondsLeft;

  /// Pours made (undo doesn't refund them).
  final int poursUsed;

  /// Customer order on this attempt, if any.
  final CustomerOrder? order;

  /// Colours packed so far, in completion order.
  final List<int> packed;

  /// Customer order progress.
  final OrderStatus orderStatus;

  BoardState get board => history.last;

  /// Key for campaign level [levelId].
  static String campaignKey(int levelId) => 'level:$levelId';

  /// Key for the Daily Challenge of [dateKey].
  static String dailyKey(String dateKey) => 'daily:$dateKey';

  /// Longest history kept; older steps are dropped (undo is limited anyway).
  static const int maxHistory = 60;

  static Map<String, Object?> _jarToJson(Jar j) => {
    'c': j.capacity,
    'l': j.layers,
    if (j.lockColor != null) 'k': j.lockColor,
  };

  static Jar _jarFromJson(Map<String, Object?> m) => Jar(
    capacity: m['c']! as int,
    layers: [for (final c in m['l']! as List) c as int],
    lockColor: m['k'] as int?,
  );

  /// JSON-safe map.
  Map<String, Object?> toJson() {
    final kept = history.length > maxHistory
        ? history.sublist(history.length - maxHistory)
        : history;
    return {
      'v': 1,
      'key': key,
      'history': [
        for (final b in kept) [for (final j in b.jars) _jarToJson(j)],
      ],
      'moves': moveCount,
      'undos': undosLeft,
      'extraJar': extraJarAdded,
      'hidden': hidden,
      if (pourLimit != null) 'limit': pourLimit,
      if (timeLimit != null) 'time': timeLimit,
      if (secondsLeft != null) 'secs': secondsLeft,
      'pours': poursUsed,
      if (order != null) 'order': {'w': order!.wants, 'p': order!.patience},
      'packed': packed,
      'ost': orderStatus.name,
    };
  }

  /// Parses [toJson] output; returns null for anything malformed.
  static CustomerOrder? _orderFromJson(Object? raw) {
    if (raw is! Map) return null;
    final w = raw['w'], p = raw['p'];
    if (w is! List || p is! int) return null;
    return CustomerOrder(wants: [for (final c in w) c as int], patience: p);
  }

  static SavedGame? fromJson(Map<String, Object?> json) {
    try {
      if (json['v'] != 1) return null;
      final history = [
        for (final b in json['history']! as List)
          BoardState([
            for (final j in b as List)
              _jarFromJson((j as Map).cast<String, Object?>()),
          ]),
      ];
      if (history.isEmpty || history.last.jars.isEmpty) return null;
      return SavedGame(
        key: json['key']! as String,
        history: history,
        moveCount: json['moves']! as int,
        undosLeft: json['undos']! as int,
        extraJarAdded: json['extraJar']! as bool,
        hidden: [for (final h in json['hidden']! as List) h as int],
        pourLimit: json['limit'] as int?,
        timeLimit: json['time'] as int?,
        secondsLeft: json['secs'] as int?,
        poursUsed: json['pours'] as int? ?? (json['moves']! as int),
        order: _orderFromJson(json['order']),
        packed: [
          for (final c in (json['packed'] as List?) ?? const []) c as int,
        ],
        orderStatus: OrderStatus.values.firstWhere(
          (o) => o.name == json['ost'],
          orElse: () => OrderStatus.waiting,
        ),
      );
    } catch (_) {
      return null;
    }
  }
}
