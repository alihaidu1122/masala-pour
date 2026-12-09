import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/game/flame/jar_component.dart';
import 'package:masala_sort/game/logic/jar.dart';

/// Rough CPU cost of drawing a full board of jars for one frame.
/// Run with: flutter test test/perf/jar_render_bench_test.dart
void main() {
  test('jar render cost (16 jars)', () {
    final jars = <JarComponent>[
      for (var i = 0; i < 16; i++)
        JarComponent(
          jarIndex: i,
          jar: i < 3
              ? Jar(capacity: 4, layers: [i, i, i, i])
              : Jar(capacity: 4, layers: [i % 7, (i + 2) % 7, (i + 4) % 7]),
          position: Vector2(100, 400),
          jarSize: Vector2(60, 130),
          onTap: (_) {},
          hiddenCount: i.isEven ? 1 : 0,
        )..skipIntro(),
    ];
    for (final j in jars) {
      j.update(2); // finish all one-shot animations
    }
    void frame() {
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      for (final j in jars) {
        j.update(1 / 60);
        j.render(c);
      }
      rec.endRecording().dispose();
    }

    for (var i = 0; i < 100; i++) {
      frame();
    }
    final sw = Stopwatch()..start();
    const n = 600;
    for (var i = 0; i < n; i++) {
      frame();
    }
    final us = sw.elapsedMicroseconds / n;
    // ignore: avoid_print
    print('BENCH jar frame: ${us.toStringAsFixed(0)} us / frame (16 jars)');
  });
}
