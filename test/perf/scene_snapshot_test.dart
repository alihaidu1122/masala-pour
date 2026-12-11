import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/config/game_config.dart';
import 'package:masala_sort/game/flame/board_background.dart';
import 'package:masala_sort/game/flame/calm_scene.dart';

void main() {
  final out = Platform.environment['SCENE_OUT'];
  testWidgets('snapshot scenes', (tester) async {
    if (out == null) return;
    for (final (i, chapter) in [
      (2, GameConfig.chapters[2]),
      (4, GameConfig.chapters[4]),
      (0, GameConfig.chapters[0]),
    ]) {
      for (final solved in [false, true]) {
        final bg = BoardBackground()
          ..size = Vector2(390, 844)
          ..theme = chapter
          ..setShelves([const Rect.fromLTWH(10, 520, 370, 18)]);
        final s = CalmSceneComponent()
          ..mood = chapter.mood
          ..size = Vector2(390, 844)
          ..setProgress(0.5);
        for (var k = 0; k < 600; k++) {
          s.update(1 / 60);
        }
        if (solved) {
          s.celebrate();
          for (var k = 0; k < 240; k++) {
            s.update(1 / 60);
          }
        }
        final rec = ui.PictureRecorder();
        final c = ui.Canvas(rec);
        bg.render(c);
        s.render(c);
        final pic = rec.endRecording();
        final bytes = await tester.runAsync(() async {
          final img = await pic.toImage(390, 844);
          return (await img.toByteData(format: ui.ImageByteFormat.png))!;
        });
        File(
          '$out/scene_${i}_${chapter.mood.name}_${solved ? 'solved' : 'play'}.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
      }
    }
  });
}
