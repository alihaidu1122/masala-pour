import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/game/controller/game_controller.dart';
import 'package:masala_sort/game/flame/jar_component.dart';
import 'package:masala_sort/game/flame/sort_game.dart';
import 'package:masala_sort/game/levels/level.dart';
import 'package:masala_sort/ui/widgets/hud.dart';

/// 10 colours × [capacity] layers in 10 jars, plus 2 empty jars.
Level _bigLevel(int capacity) => Level(
  id: 120,
  capacity: capacity,
  jars: [
    for (var i = 0; i < 10; i++)
      [for (var k = 0; k < capacity; k++) (i + k) % 10],
    [],
    [],
  ],
  par: 40,
);

class _Screen {
  const _Screen(this.name, this.size, this.padTop, this.padBottom);
  final String name;
  final Size size;
  final double padTop;
  final double padBottom;
}

const _screens = [
  _Screen('small 360x640', Size(360, 640), 24, 0),
  _Screen('Pixel 412x915', Size(412, 915), 24, 24),
];

void main() {
  for (final screen in _screens) {
    for (final capacity in [4, 5]) {
      test('${screen.name}, capacity $capacity: tap pour across rows, '
          'drag pour, undo, +1 jar', () async {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final controller = container.read(gameControllerProvider.notifier);
        controller.loadLevelData(_bigLevel(capacity));

        final game = SortGame(
          controller: controller,
          onLevelComplete: () {},
          onStuck: () {},
        );
        final compact = GameHud.useCompact(
          screen.size.height - screen.padTop - screen.padBottom,
        );
        game.topInset =
            screen.padTop + GameHud.topExtent(compact: compact, spike: false);
        game.bottomInset =
            screen.padBottom + GameHud.bottomExtent(compact: compact);
        game.onGameResize(Vector2(screen.size.width, screen.size.height));
        await game.onLoad();
        game.syncBoard(container.read(gameControllerProvider).board!);

        void run([double seconds = 3]) {
          // Unattached games don't run their own update from updateTree, so
          // tick the game and then its children.
          for (var t = 0.0; t < seconds; t += 1 / 60) {
            game.update(1 / 60);
            game.updateTree(1 / 60);
          }
        }

        List<JarComponent> jars() =>
            game.children.whereType<JarComponent>().toList()
              ..sort((a, b) => a.jarIndex.compareTo(b.jarIndex));

        void sync() =>
            game.syncBoard(container.read(gameControllerProvider).board!);

        run(1);
        expect(jars(), hasLength(12));
        final layout = game.layout!;
        expect(layout.rows, greaterThanOrEqualTo(2));

        // ── Waking from the idle pause can deliver a huge or negative frame
        //    step; a selected jar must stay on screen.
        jars()[3].onTap(3);
        game.updateTree(30);
        game.updateTree(-5);
        run(1);
        expect(jars()[3].lift.isFinite, isTrue);
        expect(jars()[3].lift, closeTo(jars()[3].jarSize.y * 0.13, 1));
        jars()[3].onTap(3); // deselect
        run(1);
        expect(jars()[3].lift, closeTo(0, 0.5));

        // ── Tap pour from the top row into an empty jar in the last row.
        final emptyIndex = 11;
        expect(layout.slots[0].row, 0);
        expect(layout.slots[emptyIndex].row, layout.rows - 1);
        final topOf0 = (0 + capacity - 1) % 10;
        jars()[0].onTap(0);
        jars()[emptyIndex].onTap(emptyIndex);
        run();
        var state = container.read(gameControllerProvider);
        expect(state.moveCount, 1);
        expect(state.board!.jars[emptyIndex].layers, [topOf0]);
        for (final j in jars()) {
          expect(j.position, j.home, reason: 'jar ${j.jarIndex} not home');
          expect(j.angle, 0);
        }

        // ── A tap in the empty margin of a cell (outside the drawn jar)
        //    still belongs to that jar and to no other.
        final cell = layout.slots[5].hitRect;
        final probe = Offset(cell.left + 2, cell.top + 2);
        for (final j in jars()) {
          final local = Vector2(
            probe.dx - (j.home.x - j.jarSize.x / 2),
            probe.dy - (j.home.y - j.jarSize.y),
          );
          expect(
            j.containsLocalPoint(local),
            j.jarIndex == 5,
            reason: 'cell probe hit jar ${j.jarIndex}',
          );
        }

        // ── Drag jar 1 and drop it over the empty jar 10's cell.
        final topOf1 = (1 + capacity - 1) % 10;
        final target = layout.slots[10];
        final dragged = jars()[1];
        dragged.onDragStarted!(1, dragged.position);
        final drop = Vector2(
          target.hitRect.center.dx,
          target.hitRect.center.dy + dragged.jarSize.y * 0.5,
        );
        dragged.position.setFrom(drop);
        dragged.onDragEnded!(1, drop);
        run();
        state = container.read(gameControllerProvider);
        expect(state.moveCount, 2);
        expect(state.board!.jars[10].layers, [topOf1]);

        // ── Undo restores the board and the jars stay in place.
        expect(controller.undo(), isNotNull);
        sync();
        run(1);
        state = container.read(gameControllerProvider);
        expect(state.moveCount, 1);
        expect(state.board!.jars[10].layers, isEmpty);
        expect(jars(), hasLength(12));

        // ── +1 Jar rebuilds the layout with 13 jars (3 rows on small
        //    screens) and the new jar accepts a pour.
        controller.addExtraJar();
        sync();
        run(1);
        expect(jars(), hasLength(13));
        final l13 = game.layout!;
        expect(l13.slots, hasLength(13));
        for (final s in l13.slots) {
          expect(s.hitRect.width, greaterThanOrEqualTo(52));
        }
        final topOf2 = (2 + capacity - 1) % 10;
        jars()[2].onTap(2);
        jars()[12].onTap(12);
        run();
        state = container.read(gameControllerProvider);
        expect(state.board!.jars[12].layers, [topOf2]);
        expect(jars()[12].jarSize.y, jars()[0].jarSize.y);

        // ── Undoing the pour and then the extra jar returns to 12 jars.
        controller.grantUndos(2);
        expect(controller.undo(), isNotNull);
        sync();
        run(1);
        expect(controller.undo(), isNotNull);
        sync();
        run(1);
        expect(jars(), hasLength(12));
        expect(game.layout!.slots, hasLength(12));
      });
    }
  }
}
