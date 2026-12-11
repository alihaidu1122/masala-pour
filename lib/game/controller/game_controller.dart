import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/game_config.dart';
import '../levels/adaptive_difficulty.dart';
import '../levels/level.dart';
import '../levels/level_repository.dart';
import '../logic/board_state.dart';
import '../logic/move.dart';
import '../logic/rules.dart';
import '../logic/undo_stack.dart';
import '../solver/solver.dart';
import 'saved_game.dart';

/// High-level phase of the game screen.
enum GamePhase {
  /// Level is loading from the repository.
  loading,

  /// Player is making moves.
  playing,

  /// A pour animation is running — input is locked.
  animating,

  /// No legal move exists and the board is not won.
  stuck,

  /// The HARD level pour limit ran out before the win.
  outOfPours,

  /// The clock ran out on a timed level before the win.
  outOfTime,

  /// Every jar is empty or a complete single-colour jar.
  won,
}

/// Immutable snapshot the UI and Flame game read.
@immutable
class GameState {
  /// Creates a fully-specified snapshot.
  const GameState({
    required this.phase,
    required this.board,
    required this.level,
    required this.moveCount,
    required this.undosLeft,
    required this.selectedJar,
    required this.extraJarAdded,
    this.hidden = const [],
    this.pourLimit,
    this.poursUsed = 0,
    this.timeLimit,
    this.secondsLeft = 0,
    this.order,
    this.packed = const [],
    this.orderStatus = OrderStatus.waiting,
  });

  /// Initial state before any level loads.
  factory GameState.loading() => const GameState(
    phase: GamePhase.loading,
    board: null,
    level: null,
    moveCount: 0,
    undosLeft: GameConfig.freeUndosPerLevel,
    selectedJar: null,
    extraJarAdded: false,
  );

  final GamePhase phase;

  /// Current board snapshot; null while loading.
  final BoardState? board;

  /// Level definition; null while loading.
  final Level? level;

  /// Moves made since the level loaded or was last restarted.
  final int moveCount;

  /// Free undos remaining.
  final int undosLeft;

  /// Index of the currently selected jar, or null.
  final int? selectedJar;

  /// Whether +1 Jar has been used this level.
  final bool extraJarAdded;

  /// Per jar: bottom layers still hidden ("?"). Only ever decreases.
  final List<int> hidden;

  /// Max pours on this attempt (HARD levels), or null for unlimited.
  final int? pourLimit;

  /// Pours made on this attempt. Undo does not give pours back.
  final int poursUsed;

  /// Seconds allowed on a timed level, or null when there is no clock.
  final int? timeLimit;

  /// Seconds left on the clock (0 when there is no clock).
  final int secondsLeft;

  /// Whether this attempt is against the clock.
  bool get isTimed => timeLimit != null;

  /// Pours left before the limit, or null when unlimited.
  int? get poursLeft =>
      pourLimit == null ? null : (pourLimit! - poursUsed).clamp(0, 9999);

  /// Customer order on this level, if any.
  final CustomerOrder? order;

  /// Colours packed so far, in the order they were completed.
  final List<int> packed;

  /// Where the customer order stands (fulfilled or left is final).
  final OrderStatus orderStatus;

  /// Hidden layers in jar [index].
  int hiddenAt(int index) => index < hidden.length ? hidden[index] : 0;

  /// Par move count from the solver; null while loading.
  int? get par => level?.par;

  /// Star rating when [phase] is [GamePhase.won]; otherwise null.
  int? get stars {
    if (phase != GamePhase.won || par == null || par! <= 0) return null;
    if (moveCount <= par!) return 3;
    if (moveCount < par! * 1.5) return 2;
    return 1;
  }

  /// Returns a copy with selected fields replaced.
  GameState copyWith({
    GamePhase? phase,
    BoardState? board,
    Level? level,
    int? moveCount,
    int? undosLeft,
    Object? selectedJar = _sentinel,
    bool? extraJarAdded,
    List<int>? hidden,
    Object? pourLimit = _sentinel,
    int? poursUsed,
    Object? timeLimit = _sentinel,
    int? secondsLeft,
    Object? order = _sentinel,
    List<int>? packed,
    OrderStatus? orderStatus,
  }) {
    return GameState(
      phase: phase ?? this.phase,
      board: board ?? this.board,
      level: level ?? this.level,
      moveCount: moveCount ?? this.moveCount,
      undosLeft: undosLeft ?? this.undosLeft,
      selectedJar: selectedJar == _sentinel
          ? this.selectedJar
          : selectedJar as int?,
      extraJarAdded: extraJarAdded ?? this.extraJarAdded,
      hidden: hidden ?? this.hidden,
      pourLimit: pourLimit == _sentinel ? this.pourLimit : pourLimit as int?,
      poursUsed: poursUsed ?? this.poursUsed,
      timeLimit: timeLimit == _sentinel ? this.timeLimit : timeLimit as int?,
      secondsLeft: secondsLeft ?? this.secondsLeft,
      order: order == _sentinel ? this.order : order as CustomerOrder?,
      packed: packed ?? this.packed,
      orderStatus: orderStatus ?? this.orderStatus,
    );
  }
}

/// Reveals hidden layers that have reached the top of their jar.
List<int> revealHidden(List<int> hidden, BoardState board) {
  return [
    for (var i = 0; i < board.jarCount; i++)
      i < hidden.length
          ? (board.jars[i].isEmpty
                ? 0
                : (hidden[i] < board.jars[i].layers.length - 1
                      ? hidden[i]
                      : board.jars[i].layers.length - 1))
          : 0,
  ];
}

// Sentinel so copyWith can distinguish explicit null from "not provided".
const Object _sentinel = Object();

// ─────────────────────────────────────────────────────────────────────────────

/// Result returned by [GameController.handleTap].
@immutable
class TapResult {
  const TapResult._(this._kind, {this.from, this.to, this.count});

  /// No action needed (tapped empty jar while nothing selected, etc.).
  static const TapResult none = TapResult._(_TapKind.none);

  /// A jar was selected.
  static const TapResult select = TapResult._(_TapKind.select);

  /// The selected jar was deselected.
  static const TapResult deselect = TapResult._(_TapKind.deselect);

  /// An illegal target was tapped — trigger a shake.
  static const TapResult illegal = TapResult._(_TapKind.illegal);

  /// A legal pour: [from], [to], and [count] are set.
  factory TapResult.pour({
    required int from,
    required int to,
    required int count,
  }) => TapResult._(_TapKind.pour, from: from, to: to, count: count);

  final _TapKind _kind;

  /// Source jar index. Only valid when [isPour].
  final int? from;

  /// Target jar index. Only valid when [isPour].
  final int? to;

  /// Layer count moved. Only valid when [isPour].
  final int? count;

  bool get isPour => _kind == _TapKind.pour;
  bool get isIllegal => _kind == _TapKind.illegal;
  bool get isSelect => _kind == _TapKind.select;
  bool get isDeselect => _kind == _TapKind.deselect;
}

enum _TapKind { none, select, deselect, illegal, pour }

// ─────────────────────────────────────────────────────────────────────────────

/// Drives all game logic; Riverpod exposes it via [gameControllerProvider].
class GameController extends Notifier<GameState> {
  /// Creates a controller. Optional [repository] is for tests.
  GameController({LevelRepository? repository})
    : _repositoryOverride = repository;

  final LevelRepository? _repositoryOverride;
  late final LevelRepository _repository;
  final _rules = const Rules();
  final _undo = UndoStack();

  @override
  GameState build() {
    _repository = _repositoryOverride ?? LevelRepository();
    return GameState.loading();
  }

  /// Public read of the current snapshot (for Flame / UI helpers).
  GameState get snapshot => state;

  // ── Level lifecycle ───────────────────────────────────────────────────────

  /// Rules for the current attempt (free undos, pour limit, order).
  LevelTuning? _tuning;

  /// Hidden-layer state before each move on the undo stack, so an undo
  /// hides again whatever that move revealed (no free peeking).
  final List<List<int>> _hiddenBefore = [];

  /// Loads [levelId] from the repository and resets all counters.
  Future<void> loadLevel(int levelId) async {
    state = GameState.loading();
    final level = await _repository.getById(levelId);
    _applyLevel(level);
  }

  /// Fetches campaign level [levelId] without loading it.
  Future<Level> fetchLevel(int levelId) => _repository.getById(levelId);

  /// Loads an already-built [level] (campaign or daily). [tuning] sets the
  /// attempt's rules; its level replaces [level] when given.
  void loadLevelData(Level level, {LevelTuning? tuning}) {
    state = GameState.loading();
    _tuning = tuning;
    _applyLevel(tuning?.level ?? level);
  }

  int get _freeUndos => _tuning?.freeUndos ?? GameConfig.freeUndosPerLevel;

  void _applyLevel(Level level) {
    final board = level.toBoardState();
    _undo.reset(board);
    _hiddenBefore.clear();
    state = GameState(
      phase: GamePhase.playing,
      board: board,
      level: level,
      moveCount: 0,
      undosLeft: _freeUndos,
      selectedJar: null,
      extraJarAdded: false,
      hidden: revealHidden(_initialHidden(level), board),
      pourLimit: _tuning?.pourLimit,
      timeLimit: _tuning?.timeLimit,
      secondsLeft: _tuning?.timeLimit ?? 0,
      order: _tuning?.order,
    );
  }

  List<int> _initialHidden(Level level) => [
    for (var i = 0; i < level.jars.length; i++) level.hiddenAt(i),
  ];

  /// Snapshot of the level in progress under [key], or null when there is
  /// nothing worth resuming (no moves yet, or the level is over).
  SavedGame? snapshotFor(String key) {
    final s = state;
    if (s.board == null || s.moveCount == 0 && s.poursUsed == 0) return null;
    if (s.phase == GamePhase.won || s.phase == GamePhase.loading) return null;
    final history = _undo.history;
    return SavedGame(
      key: key,
      history: history.isEmpty ? [s.board!] : history,
      moveCount: s.moveCount,
      undosLeft: s.undosLeft,
      extraJarAdded: s.extraJarAdded,
      hidden: s.hidden,
      pourLimit: s.pourLimit,
      poursUsed: s.poursUsed,
      timeLimit: s.timeLimit,
      secondsLeft: s.isTimed ? s.secondsLeft : null,
      order: s.order,
      packed: s.packed,
      orderStatus: s.orderStatus,
    );
  }

  /// Loads [level] and continues from [saved] (board, moves, undo history).
  /// Falls back to a fresh start if [saved] doesn't fit this level.
  void resumeLevel(Level level, SavedGame saved, {LevelTuning? tuning}) {
    state = GameState.loading();
    _tuning = tuning;
    final play = tuning?.level ?? level;
    final fits =
        saved.board.jarCount >= play.jars.length &&
        saved.board.jarCount <= play.jars.length + 1 &&
        saved.history.every((b) => b.jarCount >= play.jars.length);
    if (!fits) {
      _applyLevel(play);
      return;
    }
    final board = saved.board;
    _undo.restore(saved.history);
    _hiddenBefore.clear();
    final limit = saved.pourLimit ?? tuning?.pourLimit;
    // A resumed timed level gets at least a short grace period back.
    final timeLimit = tuning?.timeLimit == null
        ? null
        : (saved.timeLimit ?? tuning!.timeLimit);
    final secondsLeft = timeLimit == null
        ? 0
        : max(saved.secondsLeft ?? timeLimit, resumeGraceSeconds);
    state = GameState(
      phase: _phaseFor(board, saved.poursUsed, limit),
      board: board,
      level: play,
      moveCount: saved.moveCount,
      undosLeft: saved.undosLeft,
      selectedJar: null,
      extraJarAdded: saved.extraJarAdded,
      hidden: revealHidden(saved.hidden, board),
      pourLimit: limit,
      poursUsed: saved.poursUsed,
      timeLimit: timeLimit,
      secondsLeft: secondsLeft,
      order: saved.order ?? tuning?.order,
      packed: saved.packed,
      orderStatus: saved.orderStatus,
    );
  }

  GamePhase _phaseFor(BoardState board, int poursUsed, int? limit) {
    if (_rules.isWon(board)) return GamePhase.won;
    if (limit != null && poursUsed >= limit) return GamePhase.outOfPours;
    final s = state;
    if (s.isTimed && s.secondsLeft <= 0) return GamePhase.outOfTime;
    if (_rules.isStuck(board)) return GamePhase.stuck;
    return GamePhase.playing;
  }

  /// Resets the current level to its initial board.
  void restart() {
    final level = state.level;
    if (level == null) return;
    final board = level.toBoardState();
    _undo.reset(board);
    _hiddenBefore.clear();
    state = state.copyWith(
      phase: GamePhase.playing,
      board: board,
      moveCount: 0,
      undosLeft: _freeUndos,
      selectedJar: null,
      extraJarAdded: false,
      hidden: revealHidden(_initialHidden(level), board),
      poursUsed: 0,
      packed: const [],
      orderStatus: OrderStatus.waiting,
    );
  }

  /// Replaces the attempt's rules after a restart (tuning can change with
  /// each try: more pours, a spare jar).
  void retune(LevelTuning tuning) {
    _tuning = tuning;
    _applyLevel(tuning.level);
  }

  // ── Tap handling ──────────────────────────────────────────────────────────

  /// Processes a tap on jar [index] and returns what should happen visually.
  TapResult handleTap(int index) {
    final s = state;
    if (s.phase != GamePhase.playing || s.board == null) return TapResult.none;

    final selected = s.selectedJar;

    if (s.board!.jars[index].isLocked) {
      // Locked jars can't be selected or poured into.
      state = s.copyWith(selectedJar: null);
      return TapResult.illegal;
    }

    if (selected == null) {
      // Nothing selected — select this jar if non-empty.
      if (s.board!.jars[index].isEmpty) return TapResult.none;
      state = s.copyWith(selectedJar: index);
      return TapResult.select;
    }

    if (selected == index) {
      // Tap same jar — deselect.
      state = s.copyWith(selectedJar: null);
      return TapResult.deselect;
    }

    final count = _rules.pourCount(s.board!, selected, index);
    if (count == 0) {
      // Illegal target — shake and deselect.
      state = s.copyWith(selectedJar: null);
      return TapResult.illegal;
    }

    // Legal pour — lock input, clear selection.
    state = s.copyWith(phase: GamePhase.animating, selectedJar: null);
    return TapResult.pour(from: selected, to: index, count: count);
  }

  /// Attempts a direct pour from [from] to [to] (e.g. via drag-and-drop).
  TapResult attemptPour(int from, int to) {
    final s = state;
    if (s.phase != GamePhase.playing || s.board == null) return TapResult.none;
    if (from == to) {
      state = s.copyWith(selectedJar: null);
      return TapResult.deselect;
    }

    final count = _rules.pourCount(s.board!, from, to);
    if (count == 0) {
      state = s.copyWith(selectedJar: null);
      return TapResult.illegal;
    }

    // Legal pour — lock input, clear selection.
    state = s.copyWith(phase: GamePhase.animating, selectedJar: null);
    return TapResult.pour(from: from, to: to, count: count);
  }

  /// Whether pouring [from] → [to] would finish the level.
  bool wouldWin(int from, int to) {
    final board = state.board;
    if (board == null || _rules.pourCount(board, from, to) == 0) return false;
    return _rules.isWon(_rules.applyPour(board, from, to).board);
  }

  // ── Called by Flame after pour animation finishes ─────────────────────────

  /// Applies the logical pour [from] → [to] once the animation is done.
  void applyAnimationComplete(int from, int to) {
    final s = state;
    if (s.board == null) return;

    final result = _rules.applyPour(s.board!, from, to);
    final newBoard = result.board;
    _undo.push(newBoard);
    _hiddenBefore.add(s.hidden);

    final pours = s.poursUsed + 1;
    final packed = _packedAfter(s.packed, newBoard);
    state = s.copyWith(
      phase: _phaseFor(newBoard, pours, s.pourLimit),
      board: newBoard,
      moveCount: s.moveCount + 1,
      poursUsed: pours,
      hidden: revealHidden(s.hidden, newBoard),
      packed: packed,
      orderStatus: _orderAfter(s, packed, pours),
    );
  }

  /// [previous] packed colours kept while still complete, plus new ones.
  List<int> _packedAfter(List<int> previous, BoardState board) {
    final now = <int>{
      for (final jar in board.jars)
        if (jar.isComplete) jar.layers.first,
    };
    return [
      for (final c in previous)
        if (now.contains(c)) c,
      for (final c in now)
        if (!previous.contains(c)) c,
    ];
  }

  OrderStatus _orderAfter(GameState s, List<int> packed, int pours) {
    final order = s.order;
    if (order == null || s.orderStatus != OrderStatus.waiting) {
      return s.orderStatus;
    }
    return order.statusFor(packed: packed, poursUsed: pours);
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  /// Whether there is a move to take back (ignores the undo allowance).
  bool get hasUndoHistory => _undo.canUndo;

  /// Undoes the last move. Returns the restored board, or null if unavailable.
  ///
  /// Layers revealed by the undone move are hidden again, so pouring to
  /// peek and undoing doesn't give the mystery away. Pours are not refunded.
  BoardState? undo() {
    final s = state;
    // Out of pours: undo would not help (pours aren't refunded).
    if (s.phase != GamePhase.playing && s.phase != GamePhase.stuck) {
      return null;
    }
    if (s.undosLeft <= 0) return null;

    final prev = _undo.undo();
    if (prev == null) return null;

    final before = _hiddenBefore.isEmpty ? null : _hiddenBefore.removeLast();
    final hidden = before != null && before.length == prev.jarCount
        ? before
        : revealHidden(s.hidden, prev);

    state = s.copyWith(
      phase: GamePhase.playing,
      board: prev,
      moveCount: (s.moveCount - 1).clamp(0, 9999),
      undosLeft: s.undosLeft - 1,
      selectedJar: null,
      hidden: revealHidden(hidden, prev),
      packed: _packedAfter(s.packed, prev),
    );
    return prev;
  }

  /// Grants [count] extra undos (called after a rewarded ad in Phase 7).
  void grantUndos(int count) {
    state = state.copyWith(undosLeft: state.undosLeft + count);
  }

  /// The next pour of a winning line from the current board, or null when
  /// there is none (or the search gives up). Does not change any state.
  Move? hintMove({Solver solver = const Solver(nodeLimit: 60000)}) {
    final s = state;
    final board = s.board;
    if (board == null || s.phase != GamePhase.playing) return null;
    final result = solver.solveFast(board);
    if (!result.solved || result.moves.isEmpty) return null;
    return result.moves.first;
  }

  /// Seconds given back when a timed level is resumed with little time left.
  static const int resumeGraceSeconds = 15;

  /// Counts one second down on a timed level. Only runs while the player can
  /// act (or a pour is animating); the clock never ends a won level.
  void tickSecond() {
    final s = state;
    if (!s.isTimed || s.secondsLeft <= 0) return;
    if (s.phase != GamePhase.playing &&
        s.phase != GamePhase.animating &&
        s.phase != GamePhase.stuck) {
      return;
    }
    final left = s.secondsLeft - 1;
    state = s.copyWith(
      secondsLeft: left,
      // While a pour animates, the phase is settled when it lands.
      phase: left <= 0 && s.phase != GamePhase.animating
          ? GamePhase.outOfTime
          : s.phase,
      selectedJar: left <= 0 ? null : s.selectedJar,
    );
  }

  /// Adds [seconds] to the clock and resumes play.
  void grantTime(int seconds) {
    final s = state;
    if (!s.isTimed || s.board == null) return;
    state = s.copyWith(secondsLeft: s.secondsLeft + seconds);
    state = state.copyWith(
      phase: _phaseFor(s.board!, s.poursUsed, s.pourLimit),
    );
  }

  /// Takes the clock off this attempt (Timed levels switched off).
  void dropTimer() {
    final s = state;
    if (!s.isTimed) return;
    state = s.copyWith(timeLimit: null, secondsLeft: 0);
    if (s.board != null && state.phase == GamePhase.outOfTime) {
      state = state.copyWith(
        phase: _phaseFor(s.board!, s.poursUsed, s.pourLimit),
      );
    }
  }

  /// Adds [count] pours to the limit and resumes play.
  void grantPours(int count) {
    final s = state;
    if (s.pourLimit == null || s.board == null) return;
    final limit = s.pourLimit! + count;
    state = s.copyWith(
      pourLimit: limit,
      phase: _phaseFor(s.board!, s.poursUsed, limit),
    );
  }

  /// Adds one extra empty jar. Can only be used once per level.
  void addExtraJar() {
    final s = state;
    if (s.board == null || s.extraJarAdded) return;
    final newBoard = s.board!.withExtraEmptyJar();
    _undo.push(newBoard);
    _hiddenBefore.add(s.hidden);
    state = s.copyWith(
      board: newBoard,
      extraJarAdded: true,
      hidden: [...s.hidden, 0],
      phase: _phaseFor(newBoard, s.poursUsed, s.pourLimit),
    );
  }
}

// ── Riverpod provider ─────────────────────────────────────────────────────────

/// Provides the [GameController]. Override in tests with a custom notifier.
final gameControllerProvider = NotifierProvider<GameController, GameState>(
  GameController.new,
);
