import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

/// A small stream winding through the open space above the jars.
///
/// It comes in narrow from the far side and widens as it flows closer, with
/// earthy banks, grass along the edges, a few rocks with foam around them,
/// and light streaks drifting with the current.
///
/// Each packed spice sets a couple of leaves in its colour afloat, so the
/// stream fills with colour as the level is solved; winning makes the water
/// sparkle.
///
/// The still parts (banks, water, rocks) are recorded once into a picture;
/// only the moving bits are drawn each frame. No blur filters, so it stays
/// cheap on slow phones.
class RiverComponent extends PositionComponent {
  /// Creates the stream; set [size] before it renders.
  RiverComponent() : super(priority: -95);

  /// When false the water holds still (reduce motion).
  bool animate = true;

  /// Chapter glow; tints the water a little so it suits each chapter.
  Color get baseColor => _baseColor;
  set baseColor(Color value) {
    if (value == _baseColor) return;
    _baseColor = value;
    _still = null;
  }

  Color _baseColor = const Color(0xFFB388FF);

  /// Vertical band the stream lives in, as fractions of the height.
  double get bandTop => _bandTop;
  set bandTop(double v) {
    if (v == _bandTop) return;
    _bandTop = v;
    _still = null;
  }

  double get bandBottom => _bandBottom;
  set bandBottom(double v) {
    if (v == _bandBottom) return;
    _bandBottom = v;
    _still = null;
  }

  double _bandTop = 0.14;
  double _bandBottom = 0.42;

  final List<_Boat> _boats = [];
  double _time = 0;
  double _boost = 0; // 0..1, sparkles after a win
  int _nextSeed = 0;

  // Geometry, rebuilt when the size or band changes.
  ui.Picture? _still;
  Vector2? _stillSize;
  List<Offset> _center = const [];
  List<Offset> _normal = const [];
  List<double> _half = const [];

  static const int _samples = 56;
  static const int _streaks = 16;
  static const int _glints = 14;

  /// Sets the packed colours (oldest first). Each new one sets two leaves
  /// afloat; removed ones (after an undo) sink away.
  void setColors(List<Color> colors) {
    for (final b in _boats) {
      if (b.color != null) b.target = colors.contains(b.color) ? 1 : 0;
    }
    for (final c in colors) {
      if (_boats.every((b) => b.color != c || b.target == 0)) {
        for (var k = 0; k < 2; k++) {
          _boats.add(_Boat(c, _nextSeed++, start: k * 0.5));
        }
      }
    }
  }

  /// Makes the water sparkle for the win.
  void celebrate(List<Color> all) {
    setColors(all);
    _boost = 1;
  }

  /// Clears all leaves (new level).
  void reset() {
    _boats.clear();
    _boost = 0;
  }

  /// Spice colours currently afloat (for tests).
  int get ribbonCount => {
    for (final b in _boats)
      if (b.target > 0 && b.color != null) b.color,
  }.length;

  @override
  void update(double dt) {
    if (animate) _time += dt;
    for (final b in _boats) {
      final step = dt * 0.8;
      b.alpha += (b.target - b.alpha).clamp(-step, step);
    }
    _boats.removeWhere((b) => b.target == 0 && b.alpha <= 0.001);
    if (_boost > 0) _boost = math.max(0, _boost - dt * 0.2);
  }

  // ── Geometry ─────────────────────────────────────────────────────────────

  void _buildGeometry(double w, double h) {
    final top = h * _bandTop, band = h * (_bandBottom - _bandTop);
    final c = <Offset>[], half = <double>[];
    for (var i = 0; i <= _samples; i++) {
      final s = i / _samples;
      final x = -w * 0.06 + w * 1.12 * s;
      final y =
          top +
          band * (0.46 + 0.24 * s) +
          band * 0.07 * math.sin(s * math.pi * 2.2 + 0.6);
      c.add(Offset(x, y));
      // Narrow in the distance, wider as it comes closer.
      half.add(band * (0.055 + 0.075 * s) + 3);
    }
    final n = <Offset>[];
    for (var i = 0; i <= _samples; i++) {
      final a = c[math.max(0, i - 1)], b = c[math.min(_samples, i + 1)];
      final d = b - a;
      final len = d.distance == 0 ? 1.0 : d.distance;
      n.add(Offset(-d.dy / len, d.dx / len));
    }
    _center = c;
    _normal = n;
    _half = half;
  }

  /// Point on the stream at [s] (0 far, 1 near) and lateral [v] (-1..1 bank
  /// to bank).
  Offset _at(double s, double v) {
    final f = (s.clamp(0.0, 1.0)) * _samples;
    final i = f.floor().clamp(0, _samples - 1);
    final t = f - i;
    final c = Offset.lerp(_center[i], _center[i + 1], t)!;
    final n = Offset.lerp(_normal[i], _normal[i + 1], t)!;
    final hw = _half[i] + (_half[i + 1] - _half[i]) * t;
    return c + n * (hw * v);
  }

  double _halfAt(double s) {
    final f = (s.clamp(0.0, 1.0)) * _samples;
    final i = f.floor().clamp(0, _samples - 1);
    return _half[i] + (_half[i + 1] - _half[i]) * (f - i);
  }

  Path _strip(double inner, double outer, {double extra = 0}) {
    // Band between lateral positions inner..outer (in half-widths), plus a
    // fixed [extra] in pixels on the outer side.
    final p = Path();
    for (var i = 0; i <= _samples; i++) {
      final pt =
          _center[i] + _normal[i] * (_half[i] * outer + extra * outer.sign);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    for (var i = _samples; i >= 0; i--) {
      final pt = _center[i] + _normal[i] * (_half[i] * inner);
      p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  Path _edge(double v, {double extra = 0}) {
    final p = Path();
    for (var i = 0; i <= _samples; i++) {
      final pt = _center[i] + _normal[i] * (_half[i] * v + extra * v.sign);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p;
  }

  // ── Still layer ──────────────────────────────────────────────────────────

  ui.Picture _recordStill(double w, double h) {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final band = h * (_bandBottom - _bandTop);

    // Grassy ground around the stream, fading out into the backdrop so the
    // water sits in a meadow rather than on a flat colour.
    for (final (extra, alpha) in [
      (band * 0.34 + 10, 0.10),
      (band * 0.23 + 8, 0.16),
      (band * 0.14 + 6, 0.24),
    ]) {
      canvas.drawPath(
        _strip(-1, 1, extra: extra),
        Paint()..color = const Color(0xFF24401F).withValues(alpha: alpha),
      );
    }

    // Earthy banks: a soft outer shoulder, then darker wet soil at the water.
    const soil = Color(0xFF2A1810);
    canvas.drawPath(
      _strip(-1, 1, extra: band * 0.06 + 4),
      Paint()..color = soil.withValues(alpha: 0.42),
    );
    canvas.drawPath(
      _strip(-1, 1, extra: band * 0.025 + 2),
      Paint()..color = const Color(0xFF3A2414).withValues(alpha: 0.75),
    );

    // Water: deep in the middle, lighter towards the banks, hazier far away.
    final water = Color.lerp(const Color(0xFF1C6E86), _baseColor, 0.12)!;
    final shallow = Color.lerp(const Color(0xFF4FB7C9), _baseColor, 0.1)!;
    final full = _strip(-1, 1);
    canvas.drawPath(
      full,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, _center.first.dy),
          Offset(w, _center.last.dy),
          [
            shallow.withValues(alpha: 0.55),
            water.withValues(alpha: 0.9),
            water.withValues(alpha: 0.95),
          ],
          const [0, 0.45, 1],
        ),
    );
    // Shallow edges, in soft steps towards the bank.
    for (final side in [-1.0, 1.0]) {
      for (final (from, alpha) in [(0.55, 0.12), (0.7, 0.14), (0.84, 0.16)]) {
        canvas.drawPath(
          _strip(side * from, side),
          Paint()..color = shallow.withValues(alpha: alpha),
        );
      }
    }
    // Deep channel.
    canvas.drawPath(
      _strip(-0.3, 0.3),
      Paint()..color = const Color(0xFF0E4A5E).withValues(alpha: 0.35),
    );

    // Wet line and foam along the waterline.
    for (final side in [-1.0, 1.0]) {
      canvas.drawPath(
        _edge(side),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFFE6F7FA).withValues(alpha: 0.45),
      );
    }

    // Grass along the outer edges of both banks.
    final grass = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;
    final rnd = math.Random(11);
    for (final side in [-1.0, 1.0]) {
      canvas.drawPath(
        _edge(side, extra: band * 0.06 + 4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = const Color(0xFF3F7A34).withValues(alpha: 0.7),
      );
      for (var k = 0; k < 34; k++) {
        final s = (k + rnd.nextDouble() * 0.8) / 34;
        final base =
            _at(s, side) +
            _normal[(s * _samples).round()] * (side * (band * 0.06 + 3));
        final tall = 4 + rnd.nextDouble() * 6 * (0.5 + s);
        // Blades lean away from the water a little.
        for (var b = -1; b <= 1; b++) {
          final lean = Offset(b * 2.2 + side * 1.5, -tall);
          grass.color = Color.lerp(
            const Color(0xFF2F6B2A),
            const Color(0xFF7BC05A),
            rnd.nextDouble(),
          )!.withValues(alpha: 0.8);
          canvas.drawLine(base, base + lean, grass);
        }
      }
    }

    // Reeds with brown heads at a few spots along the banks.
    final reed = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4;
    for (final (rs, side) in [
      (0.12, -1.0),
      (0.47, 1.0),
      (0.74, -1.0),
      (0.95, 1.0),
    ]) {
      // Upper bank: at the waterline, growing up onto the bank. Lower bank:
      // on the outer edge, so the reeds stand in front of the water.
      final base = side < 0
          ? _at(rs, side * 1.05)
          : _at(rs, side) +
                _normal[(rs * _samples).round()] * (band * 0.06 + 4);
      for (var k = 0; k < 4; k++) {
        final tall = band * (0.12 + 0.05 * k) * (0.6 + rs * 0.6);
        final top = base + Offset((k - 1.5) * 3.2, -tall);
        reed.color = const Color(0xFF5E8F3E).withValues(alpha: 0.9);
        canvas.drawLine(base + Offset((k - 1.5) * 1.5, 0), top, reed);
        if (k.isOdd) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: top + const Offset(0, 4),
                width: 3.6,
                height: 8,
              ),
              const Radius.circular(2),
            ),
            Paint()..color = const Color(0xFF7A4A24),
          );
        }
      }
    }

    // Marigold and chilli-red flowers dotted on the grass.
    const petals = [Color(0xFFFFB627), Color(0xFFFF8C1A), Color(0xFFE5483B)];
    for (var k = 0; k < 16; k++) {
      final s = (k + rnd.nextDouble()) / 16;
      final side = k.isEven ? -1.0 : 1.0;
      final off = band * (0.08 + rnd.nextDouble() * 0.1) + 6;
      final p = _at(s, side) + _normal[(s * _samples).round()] * (side * off);
      final r = 1.6 + 1.4 * s;
      final petal = Paint()..color = petals[k % petals.length];
      for (var q = 0; q < 5; q++) {
        final a = q * math.pi * 2 / 5;
        canvas.drawCircle(
          p + Offset(math.cos(a), math.sin(a)) * r,
          r * 0.8,
          petal,
        );
      }
      canvas.drawCircle(p, r * 0.6, Paint()..color = const Color(0xFF6B3A12));
    }

    // Rocks with a light top and a dark underside.
    for (final r in _rocks) {
      final p = _at(r.s, r.v);
      final size = _halfAt(r.s) * r.size;
      final rect = Rect.fromCenter(
        center: p,
        width: size * 2,
        height: size * 1.25,
      );
      canvas.drawOval(
        rect.shift(Offset(0, size * 0.25)),
        Paint()..color = const Color(0xFF082F3B).withValues(alpha: 0.5),
      );
      canvas.drawOval(rect, Paint()..color = const Color(0xFF6E6A66));
      canvas.drawOval(
        Rect.fromLTWH(
          rect.left + size * 0.3,
          rect.top + size * 0.12,
          size * 1.1,
          size * 0.45,
        ),
        Paint()..color = const Color(0xFFA9A39C),
      );
    }

    return rec.endRecording();
  }

  static const List<_Rock> _rocks = [
    _Rock(0.28, -0.55, 0.42),
    _Rock(0.55, 0.5, 0.36),
    _Rock(0.62, 0.72, 0.24),
    _Rock(0.84, -0.35, 0.3),
  ];

  // ── Render ───────────────────────────────────────────────────────────────

  @override
  void render(Canvas canvas) {
    final w = size.x, h = size.y;
    if (w <= 0 || h <= 0) return;
    if (_still == null ||
        _stillSize == null ||
        (_stillSize!.x - w).abs() > 0.5 ||
        (_stillSize!.y - h).abs() > 0.5) {
      _buildGeometry(w, h);
      _still?.dispose();
      _still = _recordStill(w, h);
      _stillSize = Vector2(w, h);
    }
    canvas.drawPicture(_still!);

    final clip = _strip(-1, 1);
    canvas
      ..save()
      ..clipPath(clip);
    _drawStreaks(canvas);
    _drawRipples(canvas);
    _drawGlints(canvas);
    canvas.restore();
    _drawBoats(canvas);
  }

  /// Light streaks carried along by the current.
  void _drawStreaks(Canvas canvas) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final rnd = math.Random(3);
    for (var k = 0; k < _streaks; k++) {
      final speed = 0.035 + rnd.nextDouble() * 0.03;
      final v = -0.75 + rnd.nextDouble() * 1.5;
      final len = 0.04 + rnd.nextDouble() * 0.05;
      final phase = rnd.nextDouble();
      final s0 = (phase + _time * speed) % 1.0;
      // Fade in and out along the way.
      final a = math.sin(s0 * math.pi);
      final path = Path();
      for (var j = 0; j <= 6; j++) {
        final s = s0 + len * j / 6;
        final wob = 0.06 * math.sin(_time * 1.3 + k + j * 0.7);
        final pt = _at(s, v + wob);
        j == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      paint
        ..strokeWidth = 1.1 + 1.2 * s0
        ..color = const Color(0xFFDDF6FB).withValues(alpha: 0.38 * a);
      canvas.drawPath(path, paint);
    }
  }

  /// Foam and spreading rings just behind each rock.
  void _drawRipples(Canvas canvas) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 0; i < _rocks.length; i++) {
      final r = _rocks[i];
      final hw = _halfAt(r.s);
      final rock = hw * r.size;
      // V-shaped wake trailing downstream.
      for (final side in [-1.0, 1.0]) {
        final wake = Path();
        for (var j = 0; j <= 5; j++) {
          final ds = j * 0.012;
          final dv = side * (rock / hw) * (0.9 + j * 0.25);
          final wob = 0.04 * math.sin(_time * 3 + j + i);
          final pt = _at(r.s + 0.01 + ds, r.v + dv + wob);
          j == 0 ? wake.moveTo(pt.dx, pt.dy) : wake.lineTo(pt.dx, pt.dy);
        }
        paint.color = const Color(0xFFF2FBFC).withValues(alpha: 0.5);
        canvas.drawPath(wake, paint);
      }
      // A ring spreading out and fading.
      final t = (_time * 0.6 + i * 0.37) % 1.0;
      final c = _at(r.s, r.v);
      paint.color = const Color(0xFFE9F8FA).withValues(alpha: 0.35 * (1 - t));
      canvas.drawOval(
        Rect.fromCenter(
          center: c,
          width: rock * (2.2 + 2.4 * t),
          height: rock * (1.3 + 1.4 * t),
        ),
        paint,
      );
    }
  }

  /// Sun or moon glints twinkling on the surface; many more after a win.
  void _drawGlints(Canvas canvas) {
    final rnd = math.Random(5);
    final count = _glints + (_boost * 26).round();
    final paint = Paint();
    for (var k = 0; k < count; k++) {
      final s = rnd.nextDouble();
      final v = -0.8 + rnd.nextDouble() * 1.6;
      final speed = 1.4 + rnd.nextDouble() * 2;
      final tw = math.max(0.0, math.sin(_time * speed + k * 1.7));
      final a = tw * tw * (0.55 + 0.45 * _boost);
      if (a < 0.02) continue;
      final p = _at((s + _time * 0.01) % 1.0, v);
      final r = 1.2 + 1.6 * s + _boost * 1.5;
      paint.color = const Color(0xFFFFFFFF).withValues(alpha: a);
      canvas
        ..drawLine(
          p - Offset(r * 1.8, 0),
          p + Offset(r * 1.8, 0),
          paint..strokeWidth = 1,
        )
        ..drawCircle(p, r * 0.6, paint);
    }
  }

  /// Leaves floating downstream: plain green ones before anything is packed,
  /// then two in each packed spice's colour.
  void _drawBoats(Canvas canvas) {
    final boats = _boats.isEmpty ? _idleBoats : _boats;
    for (final b in boats) {
      final a = b.alpha;
      if (a <= 0.01) continue;
      final speed = 0.03 + (b.seed % 3) * 0.006;
      final s = (b.start + b.seed * 0.137 + _time * speed) % 1.0;
      final v = -0.45 + ((b.seed * 0.61) % 0.9);
      final bob = math.sin(_time * 2 + b.seed) * 0.08;
      final p = _at(s, v + bob);
      // Fade at both ends of the stream.
      final edgeFade = (math.min(s, 1 - s) * 10).clamp(0.0, 1.0);
      final alpha = a * edgeFade;
      if (alpha <= 0.01) continue;
      final len = 4.5 + 6 * s;
      final dir = _at(s + 0.01, v) - _at(s, v);
      final ang = math.atan2(dir.dy, dir.dx) + math.sin(_time + b.seed) * 0.4;
      final color = b.color ?? const Color(0xFF6DBE4B);
      canvas
        ..save()
        ..translate(p.dx, p.dy)
        ..rotate(ang);
      final leaf = Path()
        ..moveTo(-len, 0)
        ..quadraticBezierTo(0, -len * 0.55, len, 0)
        ..quadraticBezierTo(0, len * 0.55, -len, 0)
        ..close();
      // Little shadow on the water, then the leaf and its vein.
      canvas
        ..drawPath(
          leaf.shift(const Offset(1, 1.6)),
          Paint()
            ..color = const Color(0xFF062A35).withValues(alpha: 0.35 * alpha),
        )
        ..drawPath(leaf, Paint()..color = color.withValues(alpha: alpha))
        ..drawLine(
          Offset(-len * 0.8, 0),
          Offset(len * 0.8, 0),
          Paint()
            ..strokeWidth = 0.8
            ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.45 * alpha),
        )
        ..restore();
    }
  }

  static final List<_Boat> _idleBoats = [
    _Boat(null, 1, start: 0.1),
    _Boat(null, 4, start: 0.6),
  ];

  @override
  void onRemove() {
    _still?.dispose();
    _still = null;
    super.onRemove();
  }
}

class _Boat {
  _Boat(this.color, this.seed, {this.start = 0})
    : alpha = color == null ? 0.85 : 0;
  final Color? color;
  final int seed;
  final double start;
  double alpha;
  double target = 1;
}

class _Rock {
  const _Rock(this.s, this.v, this.size);
  final double s;
  final double v;
  final double size;
}
