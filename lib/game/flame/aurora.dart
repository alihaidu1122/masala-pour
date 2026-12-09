import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

/// Spice aurora: soft light ribbons high above the jars. Each packed spice
/// adds a ribbon in its colour, so the sky fills up as the level is solved.
class AuroraComponent extends PositionComponent {
  /// Creates the aurora; set [size] before it renders.
  AuroraComponent() : super(priority: -95);

  /// When false the ribbons hold still (reduce motion).
  bool animate = true;

  /// Faint ribbon shown before anything is packed.
  Color baseColor = const Color(0xFFB388FF);

  /// Vertical band the ribbons live in, as fractions of the height.
  double bandTop = 0.14;
  double bandBottom = 0.42;

  final List<_Ribbon> _ribbons = [];
  double _time = 0;
  double _boost = 0; // 0..1, flares after a win

  /// Sets the packed colours (oldest first). New ones fade in; removed ones
  /// (after an undo) fade out.
  void setColors(List<Color> colors) {
    for (final r in _ribbons) {
      r.target = colors.contains(r.color) ? 1 : 0;
    }
    for (final c in colors) {
      if (_ribbons.every((r) => r.color != c)) {
        _ribbons.add(_Ribbon(c, _ribbons.length));
      }
    }
  }

  /// Brightens every ribbon for the win.
  void celebrate(List<Color> all) {
    setColors(all);
    _boost = 1;
  }

  /// Clears all ribbons (new level).
  void reset() {
    _ribbons.clear();
    _boost = 0;
  }

  /// Ribbons currently shown (for tests).
  int get ribbonCount => _ribbons.where((r) => r.target > 0).length;

  @override
  void update(double dt) {
    if (animate) _time += dt;
    for (final r in _ribbons) {
      final step = dt * 0.9;
      r.alpha += (r.target - r.alpha).clamp(-step, step);
    }
    _ribbons.removeWhere((r) => r.target == 0 && r.alpha <= 0.001);
    if (_boost > 0) _boost = math.max(0, _boost - dt * 0.18);
  }

  @override
  void render(Canvas canvas) {
    final w = size.x, h = size.y;
    if (w <= 0 || h <= 0) return;
    final top = h * bandTop, bottom = h * bandBottom;
    final band = bottom - top;

    if (_ribbons.isEmpty) {
      _drawRibbon(canvas, w, top + band * 0.45, band, baseColor, 0.22, 0.4);
      return;
    }
    final n = _ribbons.length;
    for (var i = 0; i < n; i++) {
      final r = _ribbons[i];
      if (r.alpha <= 0) continue;
      final cy = top + band * (n == 1 ? 0.45 : 0.15 + 0.7 * i / (n - 1));
      final strength = (0.42 + 0.3 * _boost) * r.alpha;
      _drawRibbon(canvas, w, cy, band, r.color, strength, r.seed.toDouble());
    }
  }

  void _drawRibbon(
    Canvas canvas,
    double w,
    double cy,
    double band,
    Color color,
    double strength,
    double seed,
  ) {
    final t = _time;
    final amp = band * 0.22;
    final thick = band * 0.55;
    final edge = <Offset>[];
    for (var x = -20.0; x <= w + 20; x += 12) {
      final u = x / w;
      final y =
          cy +
          amp * math.sin(u * math.pi * 1.4 + t * 0.35 + seed * 1.3) +
          amp * 0.35 * math.sin(u * math.pi * 3.8 - t * 0.5 + seed * 2.1);
      edge.add(Offset(x, y));
    }
    final path = Path()..moveTo(edge.first.dx, edge.first.dy);
    for (final p in edge.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    for (final p in edge.reversed) {
      path.lineTo(p.dx, p.dy + thick);
    }
    path.close();
    final rect = Rect.fromLTWH(0, cy - amp * 1.4, w, thick + amp * 2.8);
    canvas.drawPath(
      path,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0),
            color.withValues(alpha: 0.55 * strength),
            color.withValues(alpha: 0.18 * strength),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.3, 0.62, 1],
        ).createShader(rect),
    );
    // Bright crest along the top edge.
    final crest = Path()..moveTo(edge.first.dx, edge.first.dy + thick * 0.28);
    for (final p in edge.skip(1)) {
      crest.lineTo(p.dx, p.dy + thick * 0.28);
    }
    canvas.drawPath(
      crest,
      Paint()
        ..blendMode = BlendMode.plus
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = color.withValues(alpha: 0.5 * strength),
    );
  }
}

class _Ribbon {
  _Ribbon(this.color, this.seed);
  final Color color;
  final int seed;
  double alpha = 0;
  double target = 1;
}
