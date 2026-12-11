import 'package:flame/components.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/game/controller/game_controller.dart';
import 'package:masala_sort/game/flame/sort_game.dart';
import 'package:masala_sort/game/levels/level.dart';

void main() {
  const level = Level(
    id: 9,
    capacity: 2,
    jars: [
      [0, 0],
      [1, 1],
      [],
    ],
    par: 1,
  );

  test('syncBoard before the first layout does not crash (next level)', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final game = SortGame(
      controller: c.read(gameControllerProvider.notifier),
      onLevelComplete: () {},
      onStuck: () {},
    );
    expect(() => game.syncBoard(level.toBoardState()), returnsNormally);
  });

  test('stream carries leaves for each packed spice', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final game = SortGame(
      controller: c.read(gameControllerProvider.notifier),
      onLevelComplete: () {},
      onStuck: () {},
    );
    game.onGameResize(Vector2(400, 800));
    game.syncBoard(level.toBoardState());
    expect(game.river.ribbonCount, 2);
  });
}
