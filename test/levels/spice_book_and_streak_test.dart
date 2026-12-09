import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/rewards/reward_rules.dart';
import 'package:masala_sort/game/levels/daily_challenge.dart';
import 'package:masala_sort/game/levels/spice_book.dart';

void main() {
  group('Spice Book', () {
    test('unlock levels match the first level each spice appears in', () {
      final raw = jsonDecode(
        File('assets/levels/levels_001_300.json').readAsStringSync(),
      );
      final levels = (raw is Map ? raw['levels'] : raw) as List;
      final first = <int, int>{};
      for (final l in levels) {
        for (final jar in (l as Map)['jars'] as List) {
          for (final c in jar as List) {
            first.putIfAbsent(c as int, () => l['id'] as int);
          }
        }
      }
      for (final e in SpiceBook.entries) {
        expect(e.unlockLevel, first[e.colorId], reason: e.name);
      }
      expect(SpiceBook.entries, hasLength(first.length));
    });

    test('found count, next and new-at', () {
      expect(SpiceBook.foundCount(1), 1);
      expect(SpiceBook.foundCount(9), 4);
      expect(SpiceBook.nextAfter(9)!.unlockLevel, 10);
      expect(SpiceBook.newAt(15)!.name, 'Butterfly Pea');
      expect(SpiceBook.newAt(16), isNull);
      expect(SpiceBook.nextAfter(300), isNull);
    });
  });

  group('daily streak', () {
    final today = DateTime(2026, 12, 9);
    String k(int daysAgo) =>
        DailyChallenge.dateKey(today.subtract(Duration(days: daysAgo)));

    test('counts back from today, or from yesterday until midnight', () {
      expect(DailyChallenge.streak({}, today), 0);
      expect(DailyChallenge.streak({k(1), k(2)}, today), 2);
      expect(DailyChallenge.streak({k(0), k(1), k(2)}, today), 3);
      expect(DailyChallenge.streak({k(0), k(2)}, today), 1);
      expect(DailyChallenge.streak({k(2), k(3)}, today), 0);
    });

    test('streak day for today and the coin ladder', () {
      expect(DailyChallenge.streakDayForToday({k(1), k(2)}, today), 3);
      expect(DailyChallenge.streakDayForToday({k(0), k(1)}, today), 2);
      expect(RewardRules.dailyCoinsForStreak(1), 15);
      expect(RewardRules.dailyCoinsForStreak(7), 40);
      expect(RewardRules.dailyCoinsForStreak(8), 15);
    });

    test('route chest opens on every 5th (HARD) level', () {
      expect(RewardRules.routeChestStep(1), 1);
      expect(RewardRules.routeChestStep(9), 4);
      expect(RewardRules.routeChestStep(10), 5);
      expect(RewardRules.routeChestStep(11), 1);
    });
  });
}
