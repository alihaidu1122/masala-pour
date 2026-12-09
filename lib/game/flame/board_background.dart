import 'dart:math';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../../config/game_config.dart';

/// Calm chapter backdrop with a soft centre glow, a few slow sparkles, and
/// subtle glass shelves that keep attention on the spice layers.
class BoardBackground extends PositionComponent {
  /// Creates the background; call [setShelves] after layout.
  BoardBackground() : super(priority: -100);

  final List<Rect> _shelves = [];

  /// Chapter backdrop colours.
  ChapterTheme theme = GameConfig.chapters.first;
  double _time = 0;

  static final List<_Mote> _motes = List.generate(10, (i) {
    final r = Random(i * 101 + 3);
    return _Mote(
      r.nextDouble(),
      r.nextDouble(),
      1.2 + r.nextDouble() * 2.6,
      0.15 + r.nextDouble() * 0.35,
      r.nextDouble() * pi * 2,
    );
  });

  /// Replaces the shelf rectangles (world coordinates).
  void setShelves(List<Rect> shelves) {
    _shelves
      ..clear()
      ..addAll(shelves);
    _invalidate();
  }

  // Gradients and shelves never move: record them once and replay.
  ui.Picture? _staticPic;
  Object? _staticKey;

  void _invalidate() {
    _staticPic?.dispose();
    _staticPic = null;
  }

  @override
  void onRemove() {
    _invalidate();
    super.onRemove();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final w = size.x;
    final h = size.y;
    if (w <= 0 || h <= 0) return;
    final key = (w, h, theme);
    if (_staticPic == null || _staticKey != key) {
      _invalidate();
      final rec = ui.PictureRecorder();
      _paintStatic(Canvas(rec), w, h);
      _staticPic = rec.endRecording();
      _staticKey = key;
    }
    canvas.drawPicture(_staticPic!);

    // Floating sparkles (a soft dot; no blur filter, which is slow on
    // low-end GPUs).
    final mote = Paint();
    for (final m in _motes) {
      final y = (m.y - _time * m.speed * 0.04) % 1.0;
      final x = m.x + sin(_time * 0.6 + m.phase) * 0.015;
      final tw = 0.35 + 0.65 * (sin(_time * 1.8 + m.phase) * 0.5 + 0.5);
      mote.color = Color.fromRGBO(255, 235, 205, 0.10 * tw);
      canvas.drawCircle(Offset(x * w, y * h), m.r, mote);
    }
  }

  void _paintStatic(Canvas canvas, double w, double h) {
    final full = Rect.fromLTWH(0, 0, w, h);

    canvas.drawRect(
      full,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [theme.top, theme.bottom],
        ).createShader(full),
    );
    canvas.drawRect(
      full,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.05),
          radius: 0.75,
          colors: [
            theme.glow.withValues(alpha: 0.34),
            theme.glow.withValues(alpha: 0.0),
          ],
        ).createShader(full),
    );

    for (final s in _shelves) {
      _drawShelf(canvas, s);
    }
  }

  void _drawShelf(Canvas canvas, Rect s) {
    // A wooden market shelf with a lit top edge and brass end caps.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        s.shift(const Offset(0, 7)),
        const Radius.circular(8),
      ),
      Paint()
        ..color = const Color(0x55000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    final rr = RRect.fromRectAndRadius(s, const Radius.circular(7));
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFD9A066), Color(0xFF9A5E2C), Color(0xFF5E3417)],
          stops: [0, 0.45, 1],
        ).createShader(s),
    );
    // Wood grain.
    final grain = Paint()
      ..color = const Color(0x2E3A1A05)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (var k = 0; k < 3; k++) {
      final y = s.top + s.height * (0.38 + k * 0.2);
      final path = Path()..moveTo(s.left + 8, y);
      for (var x = s.left + 8; x < s.right - 8; x += 24) {
        path.quadraticBezierTo(
          x + 12,
          y + ((k + x ~/ 24).isEven ? 1.2 : -1.2),
          x + 24,
          y,
        );
      }
      canvas.drawPath(path, grain);
    }
    // Lit top edge.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s.left + 2, s.top, s.width - 4, 3),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xCCFFE2B0),
    );
    // Brass caps on both ends.
    for (final x in [s.left + 3, s.right - 11]) {
      final cap = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, s.top - 1, 8, s.height + 2),
        const Radius.circular(3),
      );
      canvas.drawRRect(
        cap,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFFFE08A), Color(0xFFC78A1E)],
          ).createShader(cap.outerRect),
      );
    }
  }
}

class _Mote {
  const _Mote(this.x, this.y, this.r, this.speed, this.phase);
  final double x;
  final double y;
  final double r;
  final double speed;
  final double phase;
}
