import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/game/levels/adaptive_difficulty.dart';
import 'package:masala_sort/game/levels/level.dart';
import 'package:masala_sort/game/levels/level_repository.dart';
import 'package:masala_sort/game/logic/rules.dart';
import 'package:masala_sort/game/solver/solver.dart';

LevelResult _r({
  int par = 20,
  int moves = 20,
  int undos = 0,
  int restarts = 0,
  bool stuck = false,
  int helpers = 0,
}) => LevelResult(
  level: 1,
  par: par,
  moves: moves,
  undos: undos,
  restarts: restarts,
  stuck: stuck,
  helpers: helpers,
);

void main() {
  late List<Level> levels;

  setUpAll(() {
    levels = LevelRepository.parseLevelsJson(
      File('assets/levels/levels_001_300.json').readAsStringSync(),
    );
  });

  group('SkillProfile', () {
    test('new players are steady until a few levels are played', () {
      expect(const SkillProfile().tier, SkillTier.steady);
      final two = const SkillProfile().record(_r()).record(_r());
      expect(two.tier, SkillTier.steady);
    });

    test('at par with no help is expert', () {
      var p = const SkillProfile();
      for (var i = 0; i < 5; i++) {
        p = p.record(_r());
      }
      expect(p.tier, SkillTier.expert);
    });

    test('restarts, stuck and helpers make a player struggling', () {
      var p = const SkillProfile();
      for (var i = 0; i < 5; i++) {
        p = p.record(
          _r(moves: 34, undos: 3, restarts: 2, stuck: true, helpers: 1),
        );
      }
      expect(p.tier, SkillTier.struggling);
    });

    test('recent levels outweigh old ones and the window is capped', () {
      var p = const SkillProfile();
      for (var i = 0; i < 8; i++) {
        p = p.record(_r(moves: 40, restarts: 3, stuck: true));
      }
      for (var i = 0; i < 6; i++) {
        p = p.record(_r());
      }
      expect(p.recent, hasLength(SkillProfile.window));
      expect(p.tier, isNot(SkillTier.struggling));
    });

    test('round-trips through JSON and skips bad entries', () {
      final p = const SkillProfile().record(_r(undos: 2)).record(_r());
      final back = SkillProfile.fromJson([...p.toJson(), 'junk', {}]);
      expect(back.recent, hasLength(2));
      expect(back.recent.first.undos, 2);
      expect(SkillProfile.fromJson('nope').recent, isEmpty);
    });
  });

  group('CustomerOrder', () {
    const order = CustomerOrder(wants: [3, 5], patience: 10);

    test('fulfilled when packed in order in time', () {
      expect(
        order.statusFor(packed: [1, 3, 5], poursUsed: 9),
        OrderStatus.fulfilled,
      );
    });

    test('left when the wrong one is packed first', () {
      expect(order.statusFor(packed: [5], poursUsed: 2), OrderStatus.left);
    });

    test('left when patience runs out', () {
      expect(order.statusFor(packed: [3], poursUsed: 10), OrderStatus.left);
      expect(order.statusFor(packed: [3], poursUsed: 9), OrderStatus.waiting);
    });
  });

  group('AdaptiveDifficulty on shipped levels', () {
    test('tutorials are never changed', () {
      for (final l in levels.take(5)) {
        final t = AdaptiveDifficulty.tune(l, tier: SkillTier.expert);
        expect(identical(t.level, l), isTrue);
        expect(t.pourLimit, isNull);
        expect(t.order, isNull);
      }
    });

    test('pour limits only on HARD levels and looser for strugglers', () {
      for (final l in levels.skip(9)) {
        final e = AdaptiveDifficulty.tune(l, tier: SkillTier.expert);
        final s = AdaptiveDifficulty.tune(l, tier: SkillTier.struggling);
        if (l.difficulty == LevelDifficulty.normal) {
          expect(e.pourLimit, isNull, reason: 'level ${l.id}');
        } else {
          expect(e.pourLimit, greaterThan(l.par), reason: 'level ${l.id}');
          expect(s.pourLimit, greaterThan(e.pourLimit!));
        }
      }
    });

    test('experts see more hidden layers, strugglers fewer', () {
      var moreForExperts = 0;
      for (final l in levels.skip(21)) {
        final e = AdaptiveDifficulty.tune(l, tier: SkillTier.expert).level;
        final s = AdaptiveDifficulty.tune(l, tier: SkillTier.struggling).level;
        int sum(Level x) => x.hidden.fold(0, (a, b) => a + b);
        expect(sum(e), greaterThanOrEqualTo(sum(l)), reason: 'level ${l.id}');
        expect(sum(s), lessThanOrEqualTo(sum(l)), reason: 'level ${l.id}');
        if (sum(e) > sum(l)) moreForExperts++;
      }
      expect(moreForExperts, greaterThan(150));
    });

    test('repeated tries add a spare jar, still solvable', () {
      final l = levels[59];
      final t = AdaptiveDifficulty.tune(
        l,
        tier: SkillTier.steady,
        attempts: 3,
      );
      expect(t.spareJar, isTrue);
      expect(t.level.jars.length, l.jars.length + 1);
      expect(t.level.jars.last, isEmpty);
    });

    test('every customer order can be met by a real solution', () {
      const rules = Rules();
      final sw = Stopwatch()..start();
      var orders = 0;
      var slowest = 0;
      for (final l in levels) {
        final t0 = sw.elapsedMilliseconds;
        final t = AdaptiveDifficulty.tune(l, tier: SkillTier.expert);
        slowest = slowest > sw.elapsedMilliseconds - t0
            ? slowest
            : sw.elapsedMilliseconds - t0;
        final order = t.order;
        if (order == null) continue;
        orders++;
        expect(order.wants.toSet(), hasLength(2));
        // Replay the solver's own solution and check the order status.
        final sol = const Solver(nodeLimit: 60000).solveFast(
          t.level.toBoardState(),
        );
        var board = t.level.toBoardState();
        final packed = <int>[];
        var status = OrderStatus.waiting;
        for (var i = 0; i < sol.moves.length; i++) {
          board = rules
              .applyPour(board, sol.moves[i].from, sol.moves[i].to)
              .board;
          for (final j in board.jars) {
            if (j.isComplete && !packed.contains(j.layers.first)) {
              packed.add(j.layers.first);
            }
          }
          status = order.statusFor(packed: packed, poursUsed: i + 1);
          if (status != OrderStatus.waiting) break;
        }
        expect(status, OrderStatus.fulfilled, reason: 'level ${l.id}');
      }
      expect(orders, greaterThan(70));
      // Runs on level load; keep it quick.
      expect(slowest, lessThan(400), reason: 'slowest tune ${slowest}ms');
    });
  });
}
