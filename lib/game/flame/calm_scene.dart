import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../../config/game_config.dart';

/// A quiet weather scene behind the jars that responds to the player.
///
/// - **Monsoon:** soft rain and drops trickling down the glass. Now and then
///   the sky glows faintly far away, just before the thunder in the rain
///   recording rolls in ([flash]). As jars are packed the rain eases off, and
///   when the level is solved it stops and a faint rainbow appears.
/// - **Garden:** slow sun rays and drifting petals; more petals bloom as jars
///   are packed.
/// - **Night:** twinkling stars and fireflies; one more firefly wakes up for
///   each packed jar, and an occasional shooting star.
///
/// Everything is drawn with plain shapes (no blur filters) so it stays cheap
/// on slow phones.
class CalmSceneComponent extends PositionComponent {
  /// Creates the scene; set [mood] and [size] before it renders.
  CalmSceneComponent() : super(priority: -90);

  /// Which scene to draw.
  CalmMood mood = CalmMood.monsoon;

  /// False hides the scene (for example when the phone asks for less motion).
  bool enabled = true;

  /// Called when a far-away lightning glow starts (monsoon only).
  void Function()? onDistantFlash;

  /// When true the scene glows on its own now and then. Turned off while the
  /// rain recording plays, which calls [flash] in time with its thunder.
  bool autoFlash = true;

  /// A far-away glow now (monsoon only, while it is still raining).
  void flash() {
    if (!enabled || mood != CalmMood.monsoon || _solved || _flashT >= 0) {
      return;
    }
    _flashT = 0;
    _flashX = 0.15 + _rnd.nextDouble() * 0.7;
    onDistantFlash?.call();
  }

  final Random _rnd = Random(7);
  double _time = 0;

  double _progressTarget = 0;
  double _progress = 0; // smoothed 0..1 share of packed jars
  bool _solved = false;
  double _solvedT = 0; // seconds since the level was solved

  /// Share of jars packed (0..1). The scene eases toward it.
  void setProgress(double value) {
    _progressTarget = value.clamp(0.0, 1.0);
    if (_progressTarget < 1) _solved = false;
  }

  /// The level is solved: rain clears, fireflies gather, petals swirl.
  void celebrate() {
    _progressTarget = 1;
    _solved = true;
    _solvedT = 0;
  }

  /// Starts a new level's scene from calm "unsolved" weather.
  void reset() {
    _progressTarget = 0;
    _progress = 0;
    _solved = false;
    _solvedT = 0;
  }

  // ── Monsoon state ─────────────────────────────────────────────────────────
  static final List<_Drop> _rain = List.generate(110, (i) {
    final r = Random(i * 37 + 5);
    return _Drop(
      r.nextDouble(),
      r.nextDouble(),
      0.55 + r.nextDouble() * 0.6,
      0.6 + r.nextDouble() * 0.8,
    );
  });
  final List<_GlassDrop> _glass = List.generate(9, (i) {
    final r = Random(i * 53 + 11);
    return _GlassDrop(
      x: r.nextDouble(),
      y: r.nextDouble(),
      r: 1.6 + r.nextDouble() * 2.4,
      speed: 0.008 + r.nextDouble() * 0.02,
      wait: r.nextDouble() * 3,
    );
  });
  double _nextFlash = 9;
  double _flashT = -1; // seconds into the current glow, <0 = none
  double _flashX = 0.7;

  // ── Garden state ──────────────────────────────────────────────────────────
  static final List<_Petal> _petals = List.generate(34, (i) {
    final r = Random(i * 71 + 3);
    return _Petal(
      r.nextDouble(),
      r.nextDouble(),
      3 + r.nextDouble() * 3.5,
      0.02 + r.nextDouble() * 0.03,
      r.nextDouble() * pi * 2,
      r.nextInt(3),
    );
  });
  static const List<Color> _petalColors = [
    Color(0xFFFFC1D9),
    Color(0xFFFFF1D6),
    Color(0xFFB9E8A8),
  ];

  // ── Night state ───────────────────────────────────────────────────────────
  static final List<_Star> _stars = List.generate(46, (i) {
    final r = Random(i * 13 + 29);
    return _Star(
      r.nextDouble(),
      r.nextDouble() * 0.5,
      0.5 + r.nextDouble() * 1.1,
      r.nextDouble() * pi * 2,
    );
  });
  static final List<_Fly> _flies = List.generate(30, (i) {
    final r = Random(i * 97 + 41);
    return _Fly(
      0.08 + r.nextDouble() * 0.84,
      0.25 + r.nextDouble() * 0.6,
      0.25 + r.nextDouble() * 0.5,
      0.2 + r.nextDouble() * 0.45,
      r.nextDouble() * pi * 2,
    );
  });
  double _nextShootingStar = 14;
  double _shootT = -1;
  Offset _shootFrom = Offset.zero;

  final Paint _paint = Paint();
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) {
    super.update(dt);
    if (!enabled) return;
    _time += dt;
    _progress += (_progressTarget - _progress) * min(1.0, dt * 0.8);
    if (_solved) _solvedT += dt;

    switch (mood) {
      case CalmMood.monsoon:
        _updateMonsoon(dt);
      case CalmMood.garden:
        break;
      case CalmMood.night:
        _updateNight(dt);
    }
  }

  void _updateMonsoon(double dt) {
    for (final g in _glass) {
      if (g.wait > 0) {
        g.wait -= dt;
        continue;
      }
      g.y += g.speed * dt * (0.6 + 0.8 * (sin(_time * 1.3 + g.x * 9) + 1) / 2);
      if (g.y > 1.05) {
        g
          ..y = -0.05
          ..x = _rnd.nextDouble()
          ..wait = 1 + _rnd.nextDouble() * 4;
      }
    }

    // Far-away glow only while it is still raining.
    if (_flashT >= 0) {
      _flashT += dt;
      if (_flashT > 2.2) _flashT = -1;
    } else if (autoFlash && !_solved && _progress < 0.8) {
      _nextFlash -= dt;
      if (_nextFlash <= 0) {
        _nextFlash = 28 + _rnd.nextDouble() * 30;
        flash();
      }
    }
  }

  void _updateNight(double dt) {
    if (_shootT >= 0) {
      _shootT += dt;
      if (_shootT > 1.1) _shootT = -1;
    } else {
      _nextShootingStar -= dt;
      if (_nextShootingStar <= 0) {
        _shootT = 0;
        _shootFrom = Offset(
          0.2 + _rnd.nextDouble() * 0.7,
          0.06 + _rnd.nextDouble() * 0.2,
        );
        _nextShootingStar = 18 + _rnd.nextDouble() * 25;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final w = size.x;
    final h = size.y;
    if (!enabled || w <= 0 || h <= 0) return;
    switch (mood) {
      case CalmMood.monsoon:
        _renderMonsoon(canvas, w, h);
      case CalmMood.garden:
        _renderGarden(canvas, w, h);
      case CalmMood.night:
        _renderNight(canvas, w, h);
    }
  }

  // ── Monsoon ───────────────────────────────────────────────────────────────

  void _renderMonsoon(Canvas canvas, double w, double h) {
    // Far-away glow: a slow, dim swell, never a white flash.
    if (_flashT >= 0) {
      final t = _flashT;
      final a = t < 0.35
          ? t / 0.35
          : t < 0.6
          ? 1 - (t - 0.35) / 0.25 * 0.5
          : t < 0.85
          ? 0.5 + (t - 0.6) / 0.25 * 0.3
          : max(0.0, 0.8 * (1 - (t - 0.85) / 1.35));
      final rect = Rect.fromCircle(
        center: Offset(_flashX * w, -h * 0.05),
        radius: w * 0.9,
      );
      _paint.shader = RadialGradient(
        colors: [
          Color.fromRGBO(200, 190, 255, 0.11 * a),
          const Color(0x00C8BEFF),
        ],
      ).createShader(rect);
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.7), _paint);
      _paint.shader = null;
    }

    // Rain eases as jars are packed and clears when the level is solved.
    var amount = 1 - 0.7 * _progress;
    if (_solved) amount *= max(0.0, 1 - _solvedT / 2.5);
    final count = (_rain.length * amount).round();
    if (count > 0) {
      final path = Path();
      const slant = 0.16;
      for (var i = 0; i < count; i++) {
        final d = _rain[i];
        final len = h * 0.028 * d.len;
        final y = ((d.y + _time * 0.55 * d.speed) % 1.15 - 0.1) * h;
        final x = ((d.x + y / h * slant * 0.3) % 1.0) * w;
        path
          ..moveTo(x, y)
          ..lineTo(x - len * slant, y + len);
      }
      _stroke
        ..color = const Color(0x2EDCE6FF)
        ..strokeWidth = 1.1;
      canvas.drawPath(path, _stroke);
    }

    // Drops trickling down the glass.
    final glassAlpha = _solved ? max(0.0, 1 - _solvedT / 4) : 1.0;
    if (glassAlpha > 0) {
      for (final g in _glass) {
        if (g.wait > 0) continue;
        final p = Offset(g.x * w, g.y * h);
        _stroke
          ..color = Color.fromRGBO(220, 230, 255, 0.05 * glassAlpha)
          ..strokeWidth = g.r * 0.7;
        canvas.drawLine(p.translate(0, -h * 0.05), p, _stroke);
        _paint.color = Color.fromRGBO(220, 230, 255, 0.13 * glassAlpha);
        canvas.drawCircle(p, g.r, _paint);
        _paint.color = Color.fromRGBO(255, 255, 255, 0.35 * glassAlpha);
        canvas.drawCircle(
          p.translate(-g.r * 0.35, -g.r * 0.35),
          g.r * 0.3,
          _paint,
        );
      }
    }

    // After the rain: a faint rainbow.
    if (_solved && _solvedT > 1.2) {
      final a = min(1.0, (_solvedT - 1.2) / 1.6);
      const bands = [
        Color(0xFFFF6B6B),
        Color(0xFFFFB347),
        Color(0xFFFFF176),
        Color(0xFF81C784),
        Color(0xFF64B5F6),
        Color(0xFFB39DDB),
      ];
      final c = Offset(w * 0.5, h * 0.5);
      _stroke.strokeWidth = w * 0.022;
      for (var i = 0; i < bands.length; i++) {
        final r = w * 0.62 - i * w * 0.022;
        _stroke.color = bands[i].withValues(alpha: 0.16 * a);
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          pi * 1.08,
          pi * 0.84,
          false,
          _stroke,
        );
      }
    }
  }

  // ── Garden ────────────────────────────────────────────────────────────────

  void _renderGarden(Canvas canvas, double w, double h) {
    // Slow, swaying sun rays from the top corner.
    for (var i = 0; i < 3; i++) {
      final sway = sin(_time * 0.25 + i * 1.7) * 0.04;
      final x0 = w * (0.1 + i * 0.22 + sway);
      final beam = Path()
        ..moveTo(x0, -10)
        ..lineTo(x0 + w * 0.1, -10)
        ..lineTo(x0 + w * (0.42 + sway), h * 0.75)
        ..lineTo(x0 + w * (0.22 + sway), h * 0.75)
        ..close();
      final a = 0.045 + 0.025 * sin(_time * 0.4 + i * 2.1);
      _paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.fromRGBO(255, 240, 200, a), const Color(0x00FFF0C8)],
      ).createShader(Rect.fromLTWH(0, 0, w, h * 0.75));
      canvas.drawPath(beam, _paint);
    }
    _paint.shader = null;

    // Drifting petals: more bloom as jars are packed; a swirl on a win.
    final share = _solved ? 1.0 : 0.3 + 0.7 * _progress;
    final count = (_petals.length * share).round();
    final speedUp = _solved ? 1 + min(1.0, _solvedT) * 0.8 : 1.0;
    for (var i = 0; i < count; i++) {
      final p = _petals[i];
      final t = _time * p.speed * speedUp;
      final y = ((p.y + t) % 1.1 - 0.05) * h;
      final x = (p.x + sin(_time * 0.5 + p.phase) * 0.04 + t * 0.15) % 1.0 * w;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(_time * 0.6 + p.phase);
      _paint.color = _petalColors[p.kind].withValues(alpha: 0.55);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: p.size * 1.7,
          height: p.size,
        ),
        _paint,
      );
      canvas.restore();
    }
  }

  // ── Night ─────────────────────────────────────────────────────────────────

  void _renderNight(Canvas canvas, double w, double h) {
    for (final s in _stars) {
      final tw = 0.35 + 0.65 * (sin(_time * 1.1 + s.phase) * 0.5 + 0.5);
      _paint.color = Color.fromRGBO(255, 250, 230, 0.32 * tw);
      canvas.drawCircle(Offset(s.x * w, s.y * h), s.r, _paint);
    }

    if (_shootT >= 0) {
      final t = _shootT / 1.1;
      final a = sin(t * pi);
      final head = Offset(
        (_shootFrom.dx + t * 0.25) * w,
        (_shootFrom.dy + t * 0.1) * h,
      );
      final tail = head.translate(-w * 0.09, -h * 0.036);
      _stroke
        ..strokeWidth = 1.4
        ..shader = LinearGradient(
          colors: [
            const Color(0x00FFFFFF),
            Color.fromRGBO(255, 255, 255, 0.55 * a),
          ],
        ).createShader(Rect.fromPoints(tail, head));
      canvas.drawLine(tail, head, _stroke);
      _stroke.shader = null;
    }

    // One more firefly wakes for every packed jar; all gather on a win.
    final share = _solved ? 1.0 : 0.25 + 0.75 * _progress;
    final count = (_flies.length * share).round();
    for (var i = 0; i < count; i++) {
      final f = _flies[i];
      final rise = _solved ? min(1.0, _solvedT / 6) * 0.15 : 0.0;
      final x = f.x + sin(_time * f.ax + f.phase) * 0.05;
      final y = f.y - rise + cos(_time * f.ay + f.phase * 1.3) * 0.04;
      final glow = 0.3 + 0.7 * pow(sin(_time * 0.9 + f.phase) * 0.5 + 0.5, 2);
      final p = Offset(x * w, y * h);
      _paint.color = Color.fromRGBO(220, 255, 140, 0.07 * glow);
      canvas.drawCircle(p, 9, _paint);
      _paint.color = Color.fromRGBO(230, 255, 150, 0.16 * glow);
      canvas.drawCircle(p, 4, _paint);
      _paint.color = Color.fromRGBO(250, 255, 200, 0.85 * glow);
      canvas.drawCircle(p, 1.5, _paint);
    }
  }
}

class _Drop {
  const _Drop(this.x, this.y, this.speed, this.len);
  final double x;
  final double y;
  final double speed;
  final double len;
}

class _GlassDrop {
  _GlassDrop({
    required this.x,
    required this.y,
    required this.r,
    required this.speed,
    required this.wait,
  });
  double x;
  double y;
  final double r;
  final double speed;
  double wait;
}

class _Petal {
  const _Petal(this.x, this.y, this.size, this.speed, this.phase, this.kind);
  final double x;
  final double y;
  final double size;
  final double speed;
  final double phase;
  final int kind;
}

class _Star {
  const _Star(this.x, this.y, this.r, this.phase);
  final double x;
  final double y;
  final double r;
  final double phase;
}

class _Fly {
  const _Fly(this.x, this.y, this.ax, this.ay, this.phase);
  final double x;
  final double y;
  final double ax;
  final double ay;
  final double phase;
}
