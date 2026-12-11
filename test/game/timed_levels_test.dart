import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/game/controller/game_controller.dart';
import 'package:masala_sort/game/controller/saved_game.dart';
import 'package:masala_sort/game/levels/adaptive_difficulty.dart';
import 'package:masala_sort/game/levels/level.dart';
import 'package:masala_sort/ui/widgets/dialogs.dart';
import 'package:masala_sort/ui/widgets/hud.dart';

Level _level(int id, {LevelDifficulty difficulty = LevelDifficulty.normal}) =>
    Level(
      id: id,
      capacity: 4,
      jars: const [
        [0, 0, 1, 1],
        [1, 1, 0, 0],
        [],
        [],
      ],
      par: 6,
      difficulty: difficulty,
    );

LevelTuning _timed(int seconds) => LevelTuning(
  level: _level(22),
  tier: SkillTier.steady,
  freeUndos: 2,
  timeLimit: seconds,
);

void main() {
  group('which levels are timed', () {
    test('every 4th normal level from 14, skipping order levels', () {
      final timed = [
        for (var id = 1; id <= 40; id++)
          if (AdaptiveDifficulty.isTimedLevel(_level(id))) id,
      ];
      expect(timed, [14, 22, 26, 34, 38]);
    });

    test('never on HARD levels', () {
      expect(
        AdaptiveDifficulty.isTimedLevel(
          _level(22, difficulty: LevelDifficulty.hard),
        ),
        isFalse,
      );
    });

    test('time scales with tier and retries, rounded to 5 s', () {
      final l = _level(22);
      final expert = AdaptiveDifficulty.timeLimitFor(l, SkillTier.expert, 0)!;
      final slow = AdaptiveDifficulty.timeLimitFor(l, SkillTier.struggling, 0)!;
      final retry = AdaptiveDifficulty.timeLimitFor(l, SkillTier.expert, 2)!;
      expect(expert, lessThan(slow));
      expect(retry, expert + 20);
      expect(expert % 5, 0);
      expect(expert, greaterThanOrEqualTo(30));
    });

    test('withoutTimer drops only the clock', () {
      final t = _timed(60).withoutTimer();
      expect(t.timeLimit, isNull);
      expect(t.level.id, 22);
      expect(t.freeUndos, 2);
    });
  });

  group('clock', () {
    late ProviderContainer c;
    late GameController ctrl;
    setUp(() {
      c = ProviderContainer();
      ctrl = c.read(gameControllerProvider.notifier);
    });
    tearDown(() => c.dispose());

    test('counts down and ends in outOfTime', () {
      ctrl.loadLevelData(_level(22), tuning: _timed(3));
      expect(c.read(gameControllerProvider).secondsLeft, 3);
      ctrl.tickSecond();
      ctrl.tickSecond();
      expect(c.read(gameControllerProvider).phase, GamePhase.playing);
      ctrl.tickSecond();
      final s = c.read(gameControllerProvider);
      expect(s.secondsLeft, 0);
      expect(s.phase, GamePhase.outOfTime);
      expect(ctrl.handleTap(0), TapResult.none, reason: 'no moves');
    });

    test('extra time resumes play', () {
      ctrl.loadLevelData(_level(22), tuning: _timed(1));
      ctrl.tickSecond();
      ctrl.grantTime(30);
      final s = c.read(gameControllerProvider);
      expect(s.secondsLeft, 30);
      expect(s.phase, GamePhase.playing);
    });

    test('switching timers off mid-level removes the clock', () {
      ctrl.loadLevelData(_level(22), tuning: _timed(1));
      ctrl.tickSecond();
      ctrl.dropTimer();
      final s = c.read(gameControllerProvider);
      expect(s.isTimed, isFalse);
      expect(s.phase, GamePhase.playing);
    });

    test('untimed levels ignore ticks', () {
      ctrl.loadLevelData(_level(22));
      ctrl.tickSecond();
      expect(c.read(gameControllerProvider).isTimed, isFalse);
      expect(c.read(gameControllerProvider).phase, GamePhase.playing);
    });

    test('resume keeps the clock, with a short grace period', () {
      ctrl.loadLevelData(_level(22), tuning: _timed(60));
      ctrl.applyAnimationComplete(0, 2);
      for (var i = 0; i < 55; i++) {
        ctrl.tickSecond();
      }
      final saved = SavedGame.fromJson(ctrl.snapshotFor('k')!.toJson());
      expect(saved?.secondsLeft, 5);
      ctrl.resumeLevel(_level(22), saved!, tuning: _timed(60));
      final s = c.read(gameControllerProvider);
      expect(s.timeLimit, 60);
      expect(s.secondsLeft, GameController.resumeGraceSeconds);
    });
  });

  test('formatClock', () {
    expect(formatClock(65), '1:05');
    expect(formatClock(9), '0:09');
    expect(formatClock(-3), '0:00');
  });

  testWidgets("Time's up dialog fits a small phone and offers both choices", (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 667));
    var more = 0;
    var restart = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => GameDialogs.showOutOfTime(
              context,
              extra: 30,
              price: 40,
              onMore: () => more++,
              onRestart: () => restart++,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text("Time's up!"), findsOneWidget);
    await tester.tap(find.text('+30 Seconds'));
    await tester.tap(find.text('Try again'));
    expect((more, restart), (1, 1));
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('clock chip shows m:ss', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: TimerChip(secondsLeft: 95))),
    );
    expect(find.text('1:35'), findsOneWidget);
  });
}
