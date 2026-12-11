import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/game/flame/jar_component.dart';
import 'package:masala_sort/game/flame/jar_style.dart';
import 'package:masala_sort/game/logic/jar.dart';

/// Writes a picture of every chapter's jar style when JAR_OUT is set.
void main() {
  final out = Platform.environment['JAR_OUT'];

  test('every chapter has a distinct style', () {
    expect(JarStyle.chapters, hasLength(12));
    expect(JarStyle.chapters.map((s) => s.name).toSet(), hasLength(12));
    expect(JarStyle.forChapter(0), same(JarStyle.classic));
    expect(JarStyle.forChapter(12), same(JarStyle.classic));
  });

  testWidgets('snapshot jar styles', (tester) async {
    if (out == null) return;
    const jw = 70.0, jh = 190.0, gap = 22.0;
    const cols = 6;
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec);
    c.drawRect(
      const Rect.fromLTWH(0, 0, cols * (jw + gap) + gap, 2 * (jh + 50) + 20),
      Paint()..color = const Color(0xFF2A0D4D),
    );
    for (var i = 0; i < JarStyle.chapters.length; i++) {
      final jar = JarComponent(
        jarIndex: i,
        jar: Jar(capacity: 4, layers: const [0, 1, 2]),
        position: Vector2.zero(),
        jarSize: Vector2(jw, jh),
        onTap: (_) {},
        style: JarStyle.chapters[i],
      )..skipIntro();
      c.save();
      c.translate(gap + (i % cols) * (jw + gap), 20 + (i ~/ cols) * (jh + 50));
      jar.render(c);
      c.restore();
    }
    final pic = rec.endRecording();
    final bytes = await tester.runAsync(() async {
      final img = await pic.toImage(
        (cols * (jw + gap) + gap).toInt(),
        (2 * (jh + 50) + 20).toInt(),
      );
      return (await img.toByteData(format: ui.ImageByteFormat.png))!;
    });
    File('$out/jar_styles.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
