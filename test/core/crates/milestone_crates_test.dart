import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/crates/milestone_crates.dart';

void main() {
  test('crates are fixed: one jar each, every jar from 1 to 11 once', () {
    expect(MilestoneCrates.levels.first, 10);
    expect(MilestoneCrates.rewards.values.toSet(), {
      for (var i = 1; i <= 11; i++) i,
    });
  });

  test('pending lists earned, unopened crates in order', () {
    expect(MilestoneCrates.pending(levelsCompleted: 9, opened: {}), isEmpty);
    expect(MilestoneCrates.pending(levelsCompleted: 10, opened: {}), [10]);
    expect(MilestoneCrates.pending(levelsCompleted: 60, opened: {25}), [
      10,
      50,
    ]);
  });

  test('next crate is the first one still ahead', () {
    expect(MilestoneCrates.next(0), 10);
    expect(MilestoneCrates.next(10), 25);
    expect(MilestoneCrates.next(250), isNull);
  });

  test('owned jars: starter plus opened crates', () {
    expect(MilestoneCrates.ownedJars({}), {0});
    expect(MilestoneCrates.ownedJars({10, 50}), {0, 1, 3});
    expect(MilestoneCrates.crateFor(0), isNull);
    expect(MilestoneCrates.crateFor(3), 50);
  });
}
