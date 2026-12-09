import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/config/game_config.dart';
import 'package:masala_sort/game/flame/calm_scene.dart';

void main() {
  CalmSceneComponent make(CalmMood mood) => CalmSceneComponent()
    ..mood = mood
    ..size = Vector2(390, 800);

  void draw(CalmSceneComponent s) {
    final rec = ui.PictureRecorder();
    s.render(ui.Canvas(rec));
    rec.endRecording().dispose();
  }

  test('every chapter has a calm mood and all three are used', () {
    final moods = GameConfig.chapters.map((c) => c.mood).toSet();
    expect(moods, CalmMood.values.toSet());
  });

  for (final mood in CalmMood.values) {
    test('$mood renders through a whole level without errors', () {
      final s = make(mood);
      for (var i = 0; i < 600; i++) {
        s
          ..setProgress(i / 600)
          ..update(1 / 60);
        draw(s);
      }
      s.celebrate();
      for (var i = 0; i < 600; i++) {
        s.update(1 / 60);
        draw(s);
      }
      // Long frames after a pause must not break anything either.
      s.update(5);
      draw(s);
    });
  }

  test('monsoon glows far away now and then, never once solved', () {
    final s = make(CalmMood.monsoon);
    var flashes = 0;
    s.onDistantFlash = () => flashes++;
    for (var t = 0.0; t < 180; t += 1 / 30) {
      s.update(1 / 30);
    }
    expect(flashes, inInclusiveRange(2, 8)); // about every 28-58 s
    final before = flashes;
    s.celebrate();
    for (var t = 0.0; t < 180; t += 1 / 30) {
      s.update(1 / 30);
    }
    expect(flashes, before);
  });

  test('disabled scene draws nothing and does not advance', () {
    final s = make(CalmMood.night)..enabled = false;
    var flashes = 0;
    s.onDistantFlash = () => flashes++;
    s.update(100);
    draw(s);
    expect(flashes, 0);
  });

  test('recording-driven glow: no random glows, flash() works', () {
    final s = make(CalmMood.monsoon)..autoFlash = false;
    var flashes = 0;
    s.onDistantFlash = () => flashes++;
    for (var t = 0.0; t < 120; t += 1 / 30) {
      s.update(1 / 30);
    }
    expect(flashes, 0);
    s.flash();
    expect(flashes, 1);
    s.flash(); // still glowing: ignored
    expect(flashes, 1);
    for (var i = 0; i < 90; i++) {
      s.update(1 / 30);
    }
    s.flash();
    expect(flashes, 2);
    s.celebrate();
    for (var i = 0; i < 90; i++) {
      s.update(1 / 30);
    }
    s.flash(); // the sky has cleared
    expect(flashes, 2);
    make(CalmMood.night).flash(); // only monsoon glows
  });
}
