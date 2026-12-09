import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/config/game_config.dart';

/// WCAG contrast ratio between two opaque colours.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('every spice reads at least 3:1 against the jar interior', () {
    for (final spice in GameConfig.spices) {
      expect(
        contrast(spice.color, GameConfig.jarInterior),
        greaterThanOrEqualTo(3.0),
        reason: '${spice.name} is too close to the jar interior',
      );
    }
  });

  test('mystery layers stand out from the interior and show a clear "?"', () {
    expect(
      contrast(GameConfig.hiddenLayerColor, GameConfig.jarInterior),
      greaterThanOrEqualTo(1.5),
    );
    expect(
      contrast(GameConfig.hiddenGlyphColor, GameConfig.hiddenLayerColor),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('jar outline is visible on every chapter background', () {
    // The outline is drawn white at 80% opacity.
    for (final chapter in GameConfig.chapters) {
      for (final bg in [chapter.top, chapter.bottom]) {
        final outline = Color.alphaBlend(const Color(0xCCFFFFFF), bg);
        expect(
          contrast(outline, bg),
          greaterThanOrEqualTo(3.0),
          reason: '${chapter.name} background hides the jar outline',
        );
      }
    }
  });

  test('the jar interior is the same opaque colour everywhere', () {
    expect(GameConfig.jarInterior.a, 1.0);
  });
}
