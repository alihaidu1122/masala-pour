import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/game/levels/level.dart';
import 'package:masala_sort/ui/widgets/hud.dart';

/// Checks that the HUD really fits inside the space the board leaves for it.
void main() {
  Future<void> pumpHud(
    WidgetTester tester, {
    required Size size,
    required bool compact,
    required LevelDifficulty difficulty,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameHud(
            levelLabel: '125',
            moveCount: 12,
            undosLeft: 3,
            par: 20,
            canUndo: true,
            canAddJar: true,
            onUndo: () {},
            onRestart: () {},
            onAddJar: () {},
            onSettings: () {},
            onHome: () {},
            difficulty: difficulty,
            compact: compact,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  for (final compact in [true, false]) {
    for (final difficulty in LevelDifficulty.values) {
      final spike = difficulty != LevelDifficulty.normal;
      testWidgets('HUD fits its reserved space '
          '(compact: $compact, ${difficulty.name})', (tester) async {
        final size = compact ? const Size(360, 616) : const Size(412, 867);
        await pumpHud(
          tester,
          size: size,
          compact: compact,
          difficulty: difficulty,
        );

        // Top bar: the moves chip is the lowest element.
        final movesBottom = tester.getRect(find.textContaining('Moves')).bottom;
        expect(
          movesBottom,
          lessThanOrEqualTo(
            GameHud.topExtent(compact: compact, spike: spike) - 2,
          ),
        );

        // Bottom bar: the action buttons start below the reserved line.
        for (final label in ['Undo', 'Restart', '+1 Jar']) {
          final top = tester.getRect(find.byTooltip(label)).top;
          expect(
            top,
            greaterThanOrEqualTo(
              size.height - GameHud.bottomExtent(compact: compact),
            ),
            reason: '$label button overlaps the board area',
          );
        }

        // Buttons stay comfortably tappable (≥ 48 dp) in compact mode.
        for (final label in ['Undo', 'Restart', '+1 Jar', 'Settings']) {
          final r = tester.getRect(find.byTooltip(label));
          expect(r.width, greaterThanOrEqualTo(48));
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
