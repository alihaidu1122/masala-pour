import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/storage/save_service.dart';
import 'package:masala_sort/game/controller/game_controller.dart';
import 'package:masala_sort/game/controller/saved_game.dart';
import 'package:masala_sort/game/levels/level.dart';
import 'package:masala_sort/game/logic/undo_stack.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Three colours, two empty jars, one lock: enough to make several moves.
final _level = Level(
  id: 15,
  capacity: 4,
  jars: [
    [0, 1, 0, 1],
    [1, 0, 1, 0],
    [2, 2, 2, 2],
    [],
    [],
  ],
  par: 8,
);

GameController _controller(ProviderContainer c) =>
    c.read(gameControllerProvider.notifier);

void _pour(GameController ctrl, int from, int to) {
  final r = ctrl.attemptPour(from, to);
  expect(r.isPour, isTrue, reason: 'pour $from→$to');
  ctrl.applyAnimationComplete(from, to);
}

void main() {
  late ProviderContainer container;

  setUp(() => container = ProviderContainer());
  tearDown(() => container.dispose());

  test('nothing to save before the first move', () {
    final ctrl = _controller(container)..loadLevelData(_level);
    expect(ctrl.snapshotFor(SavedGame.campaignKey(15)), isNull);
  });

  test('resume restores board, moves, undos, +1 jar and undo history', () {
    final ctrl = _controller(container)..loadLevelData(_level);
    _pour(ctrl, 0, 3);
    _pour(ctrl, 1, 4);
    ctrl.addExtraJar();
    _pour(ctrl, 0, 5);
    final before = container.read(gameControllerProvider);

    // Round-trip through JSON, as the app does via SaveService.
    final snap = ctrl.snapshotFor(SavedGame.campaignKey(15))!;
    final json = jsonDecode(jsonEncode(snap.toJson())) as Map<String, Object?>;
    final restored = SavedGame.fromJson(json)!;

    // A fresh controller, as after the app was killed.
    final c2 = ProviderContainer();
    addTearDown(c2.dispose);
    final ctrl2 = _controller(c2)..resumeLevel(_level, restored);
    final after = c2.read(gameControllerProvider);

    expect(after.board, before.board);
    expect(after.moveCount, 3);
    expect(after.undosLeft, before.undosLeft);
    expect(after.extraJarAdded, isTrue);
    expect(after.phase, GamePhase.playing);

    // Undo walks back through the saved history.
    expect(ctrl2.hasUndoHistory, isTrue);
    ctrl2.undo();
    ctrl2.undo();
    expect(c2.read(gameControllerProvider).moveCount, 1);
  });

  test('a snapshot that does not fit the level starts fresh', () {
    final other = SavedGame(
      key: SavedGame.campaignKey(15),
      // Saved from a different, smaller board (e.g. levels were updated).
      history: [
        Level(
          id: 1,
          capacity: 4,
          jars: [
            [0],
            [],
          ],
          par: 1,
        ).toBoardState(),
      ],
      moveCount: 4,
      undosLeft: 2,
      extraJarAdded: false,
      hidden: const [],
    );
    final ctrl = _controller(container)..resumeLevel(_level, other);
    final s = container.read(gameControllerProvider);
    expect(s.moveCount, 0);
    expect(s.board, _level.toBoardState());
    expect(ctrl.hasUndoHistory, isFalse);
  });

  test('malformed or old-format JSON is ignored', () {
    expect(SavedGame.fromJson({'v': 2}), isNull);
    expect(SavedGame.fromJson({'v': 1, 'key': 'level:3'}), isNull);
    expect(
      SavedGame.fromJson({
        'v': 1,
        'key': 'level:3',
        'history': [],
        'moves': 1,
        'undos': 3,
        'extraJar': false,
        'hidden': [],
      }),
      isNull,
    );
  });

  test('locked jars survive the round trip', () {
    final locked = Level(
      id: 33,
      capacity: 4,
      jars: [
        [0, 0, 0, 1],
        [1, 1, 1, 0],
        [],
        [2, 2, 2, 2],
      ],
      locks: [-1, -1, -1, 0],
      par: 4,
    );
    final ctrl = _controller(container)..loadLevelData(locked);
    _pour(ctrl, 0, 2);
    final snap = SavedGame.fromJson(
      jsonDecode(jsonEncode(ctrl.snapshotFor('level:33')!.toJson()))
          as Map<String, Object?>,
    )!;
    expect(snap.board.jars[3].lockColor, 0);
    expect(snap.board, container.read(gameControllerProvider).board);
  });

  test('history is capped so the save stays small', () {
    final board = _level.toBoardState();
    final big = SavedGame(
      key: 'level:15',
      history: List.filled(200, board),
      moveCount: 199,
      undosLeft: 3,
      extraJarAdded: false,
      hidden: const [],
    );
    final json = big.toJson();
    expect((json['history']! as List).length, SavedGame.maxHistory);
  });

  test('UndoStack restore keeps order and current board', () {
    final a = _level.toBoardState();
    final b = a.withExtraEmptyJar();
    final stack = UndoStack()..restore([a, b]);
    expect(stack.current, b);
    expect(stack.history, [a, b]);
    expect(stack.undo(), a);
  });

  group('SaveService slots', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await SaveService.init();
    });

    test('campaign and daily slots are independent', () async {
      final save = SaveService.instance;
      final rev = SaveService.savedGameRevision.value;
      await save.saveGameJson({'key': 'level:15'});
      await save.saveGameJson({'key': 'daily:2026-12-04'}, daily: true);
      expect(save.loadSavedGameJson()!['key'], 'level:15');
      expect(save.loadSavedGameJson(daily: true)!['key'], 'daily:2026-12-04');
      await save.clearSavedGame(daily: true);
      expect(save.loadSavedGameJson(daily: true), isNull);
      expect(save.loadSavedGameJson(), isNotNull);
      expect(SaveService.savedGameRevision.value, rev + 3);
    });
  });
}
