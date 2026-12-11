import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/game/flame/jar_component.dart';
import 'package:masala_sort/game/logic/jar.dart';

/// The jar drawing is recorded once and replayed while the jar is at rest.
/// These checks make sure a cached jar never shows stale contents.
void main() {
  JarComponent make(Jar jar, {int hidden = 0, bool cb = false}) =>
      JarComponent(
          jarIndex: 3,
          jar: jar,
          position: Vector2(40, 140),
          jarSize: Vector2(60, 130),
          onTap: (_) {},
          hiddenCount: hidden,
          colorBlindMode: cb,
        )
        ..skipIntro()
        ..update(3);

  Future<Uint8List> pixels(WidgetTester tester, JarComponent j) async {
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec)..translate(20, 30);
    j.render(c);
    final pic = rec.endRecording();
    final bytes = await tester.runAsync(() async {
      final img = await pic.toImage(100, 200);
      final data = await img.toByteData();
      img.dispose();
      return data!.buffer.asUint8List();
    });
    pic.dispose();
    return bytes!;
  }

  testWidgets('cached jar redraws after its layers change', (tester) async {
    final a = make(Jar(capacity: 4, layers: [0, 1]));
    final before = await pixels(tester, a);
    await pixels(tester, a); // replay from cache
    a.updateJar(Jar(capacity: 4, layers: [0, 1, 2]));
    final after = await pixels(tester, a);
    final fresh = await pixels(
      tester,
      make(Jar(capacity: 4, layers: [0, 1, 2])),
    );
    expect(after, isNot(equals(before)));
    expect(after, equals(fresh));
  });

  testWidgets('cached jar redraws after hidden layers are revealed', (
    tester,
  ) async {
    final a = make(Jar(capacity: 4, layers: [0, 1, 2]), hidden: 2);
    await pixels(tester, a);
    a
      ..hiddenCount = 0
      ..update(3);
    final after = await pixels(tester, a);
    final fresh = await pixels(
      tester,
      make(Jar(capacity: 4, layers: [0, 1, 2])),
    );
    expect(after, equals(fresh));
  });

  testWidgets('cached jar redraws when colour-blind symbols toggle', (
    tester,
  ) async {
    final a = make(Jar(capacity: 4, layers: [0, 1, 2]));
    await pixels(tester, a);
    a.colorBlindMode = true;
    final after = await pixels(tester, a);
    final fresh = await pixels(
      tester,
      make(Jar(capacity: 4, layers: [0, 1, 2]), cb: true),
    );
    expect(after, equals(fresh));
  });

  testWidgets('completed jar shows its seal, also after undo', (tester) async {
    final a = make(Jar(capacity: 4, layers: [0, 1, 1]));
    await pixels(tester, a);
    a
      ..updateJar(Jar(capacity: 4, layers: [1, 1, 1, 1]))
      ..update(3);
    final done = await pixels(tester, a);
    expect(
      done,
      equals(
        // Same age as `a`, so the lid's twinkle matches.
        await pixels(
          tester,
          make(Jar(capacity: 4, layers: [1, 1, 1, 1]))..update(3),
        ),
      ),
    );
    a
      ..updateJar(Jar(capacity: 4, layers: [0, 1, 1]))
      ..update(3);
    final undone = await pixels(tester, a);
    expect(
      undone,
      equals(await pixels(tester, make(Jar(capacity: 4, layers: [0, 1, 1])))),
    );
  });
}
