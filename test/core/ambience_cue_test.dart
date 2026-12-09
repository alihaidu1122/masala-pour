import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/audio/ambience_service.dart';

void main() {
  const cues = [4.2, 68.0, 214.5];
  bool hit(double a, double b) => AmbienceService.cuePassed(a, b, cues);

  test('fires when playback passes a cue', () {
    expect(hit(3.9, 4.3), isTrue);
    expect(hit(67.7, 68.0), isTrue);
    expect(hit(4.3, 4.7), isFalse);
    expect(hit(10, 10.4), isFalse);
  });

  test('fires across the loop restart', () {
    expect(hit(233.9, 0.2), isFalse);
    expect(hit(214.3, 0.1), isTrue); // passed 214.5 before wrapping
    expect(hit(233.9, 4.5), isTrue); // wrapped and passed 4.2
  });

  test('ignores a stale jump after a pause', () {
    expect(hit(1, 70), isFalse);
  });

  test('cue times sit inside the loop', () {
    for (final c in AmbienceFiles.monsoonFlashes) {
      expect(c, inExclusiveRange(0, 234));
    }
  });
}
