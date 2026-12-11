import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/game/flame/jar_component.dart';
import 'package:masala_sort/game/flame/sort_game.dart';
import 'package:masala_sort/game/logic/jar.dart';

/// Regression for the "shaking jars" bug: on a slow phone (long frames) the
/// selection-lift spring flipped above/below its target every frame and
/// dipped the jar under the shelf.
void main() {
  JarComponent makeJar() => JarComponent(
    jarIndex: 0,
    jar: Jar(capacity: 4, layers: [0, 1, 2, 3]),
    position: Vector2(100, 400),
    jarSize: Vector2(60, 130),
    onTap: (_) {},
  )..skipIntro();

  // 60 fps down to the frame cap the game applies after a hitch.
  for (final fps in [120.0, 60.0, 30.0, 24.0, 1 / SortGame.maxFrameDt]) {
    final dt = 1 / fps;

    test('lift settles smoothly at ${fps.toStringAsFixed(0)} fps', () {
      final jar = makeJar();
      final target = jar.jarSize.y * 0.13;

      List<double> run(double seconds) => [
        for (var t = 0.0; t < seconds; t += dt) (jar..update(dt)).lift,
      ];

      void expectSmooth(List<double> lifts, double goal, String phase) {
        // Never sinks below the shelf, never shoots far past the target.
        for (final l in lifts) {
          expect(
            l,
            greaterThanOrEqualTo(0),
            reason: '$phase: dipped below shelf',
          );
          expect(l, lessThan(target * 1.2), reason: '$phase: overshoot');
        }
        // No frame-to-frame jitter: direction changes at most twice
        // (one soft overshoot and settle), not every frame.
        var turns = 0;
        for (var i = 2; i < lifts.length; i++) {
          final a = lifts[i - 1] - lifts[i - 2];
          final b = lifts[i] - lifts[i - 1];
          if (a.abs() > 0.05 && b.abs() > 0.05 && a.sign != b.sign) turns++;
        }
        expect(turns, lessThanOrEqualTo(2), reason: '$phase: jitter');
        expect(lifts.last, closeTo(goal, 0.5), reason: '$phase: not settled');
      }

      jar.isSelected = true;
      expectSmooth(run(0.6), target, 'select');
      jar.isSelected = false;
      expectSmooth(run(0.6), 0, 'deselect');
    });
  }
}
