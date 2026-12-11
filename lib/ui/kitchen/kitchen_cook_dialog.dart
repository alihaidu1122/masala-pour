import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/game_config.dart';
import '../../core/audio/sound_service.dart';
import '../../core/haptics/haptics_service.dart';
import '../../core/kitchen/kitchen_catalog.dart';
import '../../core/kitchen/kitchen_controller.dart';
import '../widgets/game_ui.dart';
import 'kitchen_art.dart';

/// The celebration after cooking, in four animated scenes: Dadi cooks
/// (ingredients fly into her pot), the dish is served to the family, Moti
/// gets his treat, and his corner gets a gift.
///
/// The recipe is already saved as cooked before this starts; the
/// celebration is marked seen only at the end, so if the app closes midway
/// it plays again next time the kitchen opens.
class KitchenCookDialog extends ConsumerStatefulWidget {
  const KitchenCookDialog._(this.recipe);

  /// The recipe just cooked.
  final KitchenRecipe recipe;

  /// Seen-key for [recipeId]'s celebration.
  static String seenKey(String recipeId) => 'cook:$recipeId';

  /// Shows the celebration for [recipe].
  static Future<void> show(
    BuildContext context,
    WidgetRef ref,
    KitchenRecipe recipe,
  ) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xE6120428),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, _, _) => KitchenCookDialog._(recipe),
      transitionBuilder: (_, anim, _, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween(
            begin: 0.94,
            end: 1.0,
          ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutBack)),
          child: child,
        ),
      ),
    );
  }

  @override
  ConsumerState<KitchenCookDialog> createState() => _KitchenCookDialogState();
}

class _KitchenCookDialogState extends ConsumerState<KitchenCookDialog>
    with TickerProviderStateMixin {
  static const _steps = 4;

  /// How long each scene's main animation runs.
  static const _durations = [
    Duration(milliseconds: 3600),
    Duration(milliseconds: 1400),
    Duration(milliseconds: 2600),
    Duration(milliseconds: 1800),
  ];

  int _step = 0;

  /// The current scene's timeline (0 → 1).
  late AnimationController _scene;

  /// Never-ending clock for steam, rays, hearts and sparkles.
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  /// Ingredients already heard landing in the pot (one clink each).
  int _landed = 0;
  bool _started = false;

  bool get _calm => !loopingAnimationsEnabled(context);

  @override
  void initState() {
    super.initState();
    _scene = _newScene();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (_calm) {
      _scene.value = 1;
    } else {
      _ambient.repeat();
      _scene.forward();
    }
  }

  AnimationController _newScene() {
    final c = AnimationController(vsync: this, duration: _durations[_step]);
    c.addListener(_onTick);
    c.addStatusListener((s) {
      if (s == AnimationStatus.completed && _step == 0 && mounted) {
        ref.read(soundServiceProvider).playComplete();
        Future<void>.delayed(const Duration(milliseconds: 350), () {
          if (mounted && _step == 0) _next();
        });
      }
    });
    return c;
  }

  void _onTick() {
    if (_step != 0) return;
    final n = widget.recipe.ingredients.length;
    while (_landed < n && _scene.value >= _CookScene.landAt(_landed, n)) {
      ref.read(soundServiceProvider).playClink(index: _landed);
      ref.read(hapticsServiceProvider).tap();
      _landed++;
    }
  }

  @override
  void dispose() {
    _scene.dispose();
    _ambient.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (_step < _steps - 1) {
      final old = _scene;
      setState(() {
        _step++;
        _scene = _newScene();
      });
      old.dispose();
      if (_calm) {
        _scene.value = 1;
      } else {
        _scene.forward();
      }
      final sound = ref.read(soundServiceProvider);
      switch (_step) {
        case 1:
          sound.playWin();
        case 2:
          sound.playPour();
        default:
          sound.playRiser();
      }
      ref.read(hapticsServiceProvider).tap();
      return;
    }
    await ref
        .read(kitchenProvider.notifier)
        .markSeen(KitchenCookDialog.seenKey(widget.recipe.id));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.recipe;
    final (String title, String line, String button) = switch (_step) {
      0 => ('Dadi is cooking…', 'The whole house smells of ${r.name}!', 'Skip'),
      1 => (
        '${r.name} is ready!',
        'The family gathered on the dastarkhwan and cleaned every plate.',
        'Next',
      ),
      2 => (
        "Moti's treat",
        '"No masala for you, Moti! Here is something just for you."',
        'Next',
      ),
      _ => (
        'A gift for Moti!',
        'His corner now has ${KitchenArt.roomGift(r.id)}.',
        'Lovely!',
      ),
    };
    return SafeArea(
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            decoration: BoxDecoration(
              color: GameConfig.panel,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: GameConfig.brandAccent, width: 2.5),
              boxShadow: const [
                BoxShadow(blurRadius: 24, color: Color(0xAA000000)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 280,
                    width: double.infinity,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: AnimatedBuilder(
                        key: ValueKey(_step),
                        animation: Listenable.merge([_scene, _ambient]),
                        builder: (_, _) => switch (_step) {
                          0 => _CookScene(r, _scene.value, _ambient.value),
                          1 => _DishScene(r, _scene.value, _ambient.value),
                          2 => _TreatScene(r, _scene.value, _ambient.value),
                          _ => _GiftScene(r, _scene.value, _ambient.value),
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Column(
                    key: ValueKey(_step),
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: GameConfig.brandAccent,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        line,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: GameConfig.textLight,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_step == 0)
                  AnimatedBuilder(
                    animation: _scene,
                    builder: (_, _) => _CookingBar(value: _scene.value),
                  )
                else
                  _StepDots(step: _step, count: _steps),
                const SizedBox(height: 12),
                CandyButton(
                  label: button,
                  height: 54,
                  fontSize: 21,
                  color: _step == _steps - 1
                      ? CandyColor.green
                      : CandyColor.orange,
                  onPressed: _next,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Scene 1: Dadi cooks ─────────────────────────────────────────────────

class _CookScene extends StatelessWidget {
  const _CookScene(this.recipe, this.t, this.phase);

  final KitchenRecipe recipe;

  /// Scene timeline 0 → 1.
  final double t;

  /// Ambient clock 0 → 1, repeating.
  final double phase;

  /// Where the pot sits inside the scene (fractions of width/height).
  static const Offset pot = Offset(0.64, 0.74);

  static const double _flight = 0.22;
  static double _start(int i, int n) => 0.08 + i * (0.6 / math.max(1, n));

  /// Timeline value at which ingredient [i] of [n] lands in the pot.
  static double landAt(int i, int n) => _start(i, n) + _flight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final a = phase * 2 * math.pi;
        final potPt = Offset(pot.dx * w, pot.dy * h);
        final n = recipe.ingredients.length;
        var landed = 0;
        for (var i = 0; i < n; i++) {
          if (t >= landAt(i, n)) landed++;
        }
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            // Warm glow that brightens as the dish comes together.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.2, 0.3),
                    radius: 0.9,
                    colors: [
                      Color.lerp(
                        const Color(0xFF6A3596),
                        const Color(0xFFB0662A),
                        t,
                      )!,
                      const Color(0xFF2A0D4D),
                    ],
                  ),
                ),
              ),
            ),
            // Dadi stirring: a gentle sway from her feet.
            Positioned(
              left: w * 0.02,
              right: w * 0.02,
              top: 8,
              bottom: 0,
              child: Transform.rotate(
                angle: math.sin(a * 3) * 0.025,
                alignment: Alignment.bottomCenter,
                child: Image.asset(KitchenArt.dadiCook, fit: BoxFit.contain),
              ),
            ),
            // Steam from the pot, stronger as cooking goes on.
            Positioned.fill(
              child: CustomPaint(
                painter: _SteamPainter(
                  origin: potPt.translate(0, -h * 0.06),
                  phase: phase,
                  strength: 0.35 + 0.65 * t,
                ),
              ),
            ),
            // A puff each time an ingredient lands.
            for (var i = 0; i < n; i++)
              if (t >= landAt(i, n) && t < landAt(i, n) + 0.12)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _BurstPainter(
                      center: potPt.translate(0, -h * 0.04),
                      progress: (t - landAt(i, n)) / 0.12,
                      color: const Color(0xFFFFD36B),
                    ),
                  ),
                ),
            // Ingredients arc in from the bottom edge into the pot.
            for (var i = 0; i < n; i++)
              if (t >= _start(i, n) && t < landAt(i, n))
                _flying(
                  KitchenArt.ingredient(recipe.ingredients[i].id),
                  from: Offset(
                    w * (0.12 + 0.76 * i / math.max(1, n - 1)),
                    h + 20,
                  ),
                  to: potPt.translate(0, -h * 0.05),
                  p: Curves.easeIn.transform((t - _start(i, n)) / _flight),
                  size: 58,
                ),
            // Bought ingredients waiting their turn along the bottom.
            Positioned(
              left: 8,
              bottom: 6,
              child: Row(
                children: [
                  for (var i = 0; i < n; i++)
                    Opacity(
                      opacity: t < _start(i, n) ? 1 : 0,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Image.asset(
                          KitchenArt.ingredient(recipe.ingredients[i].id),
                          width: 34,
                          height: 34,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Positioned(right: 10, top: 10, child: _Badge(text: '$landed / $n')),
          ],
        );
      },
    );
  }

  static Widget _flying(
    String asset, {
    required Offset from,
    required Offset to,
    required double p,
    required double size,
  }) {
    // Quadratic arc that rises above both ends.
    final peak = Offset((from.dx + to.dx) / 2, math.min(from.dy, to.dy) - 90);
    final q = 1 - p;
    final pt = from * (q * q) + peak * (2 * q * p) + to * (p * p);
    final s = size * (1 - 0.45 * p);
    return Positioned(
      left: pt.dx - s / 2,
      top: pt.dy - s / 2,
      width: s,
      height: s,
      child: Transform.rotate(
        angle: p * math.pi * 1.2,
        child: Image.asset(asset, fit: BoxFit.contain),
      ),
    );
  }
}

// ── Scene 2: the dish is served ─────────────────────────────────────────

class _DishScene extends StatelessWidget {
  const _DishScene(this.recipe, this.t, this.phase);

  final KitchenRecipe recipe;
  final double t;
  final double phase;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final pop = Curves.elasticOut.transform((t / 0.75).clamp(0.0, 1.0));
        final center = Offset(w / 2, h * 0.52);
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: Image.asset(KitchenArt.dining, fit: BoxFit.cover),
            ),
            Positioned.fill(
              child: ColoredBox(color: Color.fromRGBO(30, 8, 50, 0.35 * t)),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _RaysPainter(
                  center: center,
                  turn: phase,
                  opacity: (t * 1.4).clamp(0.0, 1.0) * 0.55,
                ),
              ),
            ),
            Positioned(
              left: center.dx - 95,
              top: center.dy - 95,
              width: 190,
              height: 190,
              child: Transform.scale(
                scale: 0.2 + 0.8 * pop,
                child: Image.asset(
                  KitchenArt.dish(recipe.id),
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _SteamPainter(
                  origin: center.translate(0, -60),
                  phase: phase,
                  strength: t,
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _PetalsPainter(fall: phase, opacity: t),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ── Scene 3: Moti's treat ───────────────────────────────────────────────

class _TreatScene extends StatelessWidget {
  const _TreatScene(this.recipe, this.t, this.phase);

  final KitchenRecipe recipe;
  final double t;
  final double phase;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final slide = Curves.easeOutBack.transform((t / 0.3).clamp(0.0, 1.0));
        final eating = t > 0.3 && t < 0.92;
        final done = t >= 0.92;
        final chew = (phase * 24).floor().isEven;
        final pose = done
            ? KitchenArt.motiHappy
            : eating
            ? (chew ? KitchenArt.motiEat1 : KitchenArt.motiEat2)
            : KitchenArt.motiCurious;
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: Image.asset(
                KitchenArt.background,
                fit: BoxFit.cover,
                alignment: const Alignment(-0.7, 0.75),
              ),
            ),
            const Positioned.fill(child: ColoredBox(color: Color(0x55200838))),
            // Moti, with a little bob while he eats.
            Positioned(
              left: w * 0.06,
              bottom: 6 + (eating && !chew ? 3.0 : 0.0),
              width: w * 0.62,
              height: h * 0.86,
              child: Image.asset(
                pose,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                gaplessPlayback: true,
              ),
            ),
            // The treat slides in from the right.
            Positioned(
              left: w * (1.05 - 0.42 * slide),
              bottom: 10,
              width: w * 0.3,
              child: Opacity(
                opacity: done ? 0 : 1,
                child: Image.asset(KitchenArt.treat(recipe.id)),
              ),
            ),
            if (eating || done)
              Positioned.fill(
                child: CustomPaint(
                  painter: _HeartsPainter(
                    origin: Offset(w * 0.37, h * 0.32),
                    phase: phase,
                  ),
                ),
              ),
            if (done)
              Positioned(
                right: 14,
                top: 18,
                child: Transform.scale(
                  scale: Curves.elasticOut.transform(
                    ((t - 0.92) / 0.08).clamp(0.0, 1.0),
                  ),
                  child: const _Badge(text: 'Purrr… ♥'),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ── Scene 4: the room gift ──────────────────────────────────────────────

class _GiftScene extends StatelessWidget {
  const _GiftScene(this.recipe, this.t, this.phase);

  final KitchenRecipe recipe;
  final double t;
  final double phase;

  /// Gift items for each recipe: (picture, centre x, bottom, width), all
  /// as fractions of the scene.
  List<(String, double, double, double)> get _items => switch (recipe.id) {
    'aloo_paratha' => [
      (KitchenArt.cushion, 0.36, 0.04, 0.62),
      (KitchenArt.yarn, 0.80, 0.03, 0.18),
    ],
    'kheer' => [
      (KitchenArt.windowSeat, 0.40, 0.30, 0.70),
      (KitchenArt.lantern, 0.84, 0.48, 0.16),
    ],
    _ => [(KitchenArt.catHouse, 0.62, 0.04, 0.56)],
  };

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final items = _items;
        final children = <Widget>[
          Positioned.fill(
            child: Image.asset(
              KitchenArt.background,
              fit: BoxFit.cover,
              alignment: const Alignment(-0.7, 0.75),
            ),
          ),
        ];
        for (var i = 0; i < items.length; i++) {
          final (asset, x, bottom, width) = items[i];
          final start = 0.1 + i * 0.25;
          final p = ((t - start) / 0.45).clamp(0.0, 1.0);
          if (p <= 0) continue;
          final drop = Curves.bounceOut.transform(p);
          final iw = w * width;
          children.add(
            Positioned(
              left: w * x - iw / 2,
              bottom: h * bottom + (1 - drop) * h,
              width: iw,
              child: Image.asset(asset, fit: BoxFit.contain),
            ),
          );
        }
        // Moti hops for joy once the gifts have landed.
        final joy = t > 0.75;
        children.add(
          Positioned(
            left: recipe.id == 'biryani' ? w * 0.02 : w * 0.16,
            bottom:
                h * 0.05 +
                (joy ? 14 * math.sin(((t - 0.75) / 0.25) * math.pi) : 0),
            width: w * 0.4,
            child: Image.asset(
              joy ? KitchenArt.motiHappy : KitchenArt.motiCurious,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          ),
        );
        children.add(
          Positioned.fill(
            child: CustomPaint(
              painter: _TwinklePainter(
                phase: phase,
                opacity: (t * 1.5).clamp(0.0, 1.0),
              ),
            ),
          ),
        );
        return Stack(clipBehavior: Clip.hardEdge, children: children);
      },
    );
  }
}

// ── Small pieces ────────────────────────────────────────────────────────

class _CookingBar extends StatelessWidget {
  const _CookingBar({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.local_fire_department_rounded,
          color: Color(0xFFFF9A3C),
          size: 22,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 10,
              backgroundColor: const Color(0x33FFFFFF),
              color: const Color(0xFFFFB347),
            ),
          ),
        ),
      ],
    );
  }
}

class _StepDots extends StatelessWidget {
  const _StepDots({required this.step, required this.count});
  final int step;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: i == step ? 18 : 7,
            height: 7,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: i == step
                  ? GameConfig.brandAccent
                  : const Color(0x55FFFFFF),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xEEFFF8E7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2C48A)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF5A2A0C),
          fontSize: 14,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

/// Soft wisps of steam rising and swaying from [origin].
class _SteamPainter extends CustomPainter {
  _SteamPainter({
    required this.origin,
    required this.phase,
    required this.strength,
  });

  final Offset origin;
  final double phase;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0) return;
    final paint = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    for (var i = 0; i < 7; i++) {
      final life = (phase * 3 + i / 7) % 1.0;
      final x =
          origin.dx + (i - 3) * 7 + math.sin((life * 2 + i) * math.pi) * 12;
      final y = origin.dy - life * 110;
      paint.color = Color.fromRGBO(255, 255, 255, (1 - life) * 0.38 * strength);
      canvas.drawCircle(Offset(x, y), 7 + life * 16, paint);
    }
  }

  @override
  bool shouldRepaint(_SteamPainter old) => true;
}

/// A ring and sparks bursting out from [center].
class _BurstPainter extends CustomPainter {
  _BurstPainter({
    required this.center,
    required this.progress,
    required this.color,
  });

  final Offset center;
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final o = (1 - progress).clamp(0.0, 1.0);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = color.withValues(alpha: o * 0.8);
    canvas.drawCircle(center, 10 + 30 * progress, ring);
    final dot = Paint()..color = color.withValues(alpha: o);
    for (var i = 0; i < 8; i++) {
      final ang = i * math.pi / 4;
      canvas.drawCircle(
        center + Offset(math.cos(ang), math.sin(ang)) * (14 + 34 * progress),
        3,
        dot,
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => true;
}

/// Slowly turning golden rays behind the dish.
class _RaysPainter extends CustomPainter {
  _RaysPainter({
    required this.center,
    required this.turn,
    required this.opacity,
  });

  final Offset center;
  final double turn;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final r = size.longestSide;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          Color.fromRGBO(255, 214, 110, opacity),
          const Color(0x00FFD66E),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: r * 0.6));
    const rays = 12;
    for (var i = 0; i < rays; i++) {
      final a = turn * 2 * math.pi / 3 + i * 2 * math.pi / rays;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + math.cos(a - 0.11) * r,
          center.dy + math.sin(a - 0.11) * r,
        )
        ..lineTo(
          center.dx + math.cos(a + 0.11) * r,
          center.dy + math.sin(a + 0.11) * r,
        )
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => true;
}

/// Rose and marigold petals drifting down.
class _PetalsPainter extends CustomPainter {
  _PetalsPainter({required this.fall, required this.opacity});

  final double fall;
  final double opacity;

  static final _seed = List.generate(18, (i) {
    final r = math.Random(i * 7919);
    return (r.nextDouble(), r.nextDouble(), 0.6 + r.nextDouble() * 0.8);
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    for (final (x0, off, speed) in _seed) {
      final life = (fall * speed * 2 + off) % 1.0;
      final x = x0 * size.width + math.sin(life * 6 + off * 9) * 14;
      final y = -12 + life * (size.height + 24);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(life * 6 + off * 4)
        ..drawOval(
          const Rect.fromLTWH(-6, -3.5, 12, 7),
          Paint()
            ..color = Color.lerp(
              const Color(0xFFF48FB1),
              const Color(0xFFFFB74D),
              off,
            )!.withValues(alpha: 0.85 * opacity),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PetalsPainter old) => true;
}

/// Little hearts floating up from Moti.
class _HeartsPainter extends CustomPainter {
  _HeartsPainter({required this.origin, required this.phase});

  final Offset origin;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 5; i++) {
      final life = (phase * 4 + i / 5) % 1.0;
      final p = origin.translate(
        math.sin((life + i) * 5) * 18 + (i - 2) * 10,
        -life * 90,
      );
      final s = 8 + life * 6;
      final heart = Path()
        ..moveTo(p.dx, p.dy + s * 0.35)
        ..cubicTo(
          p.dx - s,
          p.dy - s * 0.4,
          p.dx - s * 0.4,
          p.dy - s,
          p.dx,
          p.dy - s * 0.4,
        )
        ..cubicTo(
          p.dx + s * 0.4,
          p.dy - s,
          p.dx + s,
          p.dy - s * 0.4,
          p.dx,
          p.dy + s * 0.35,
        );
      canvas.drawPath(
        heart,
        Paint()..color = Color.fromRGBO(255, 92, 122, (1 - life) * 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(_HeartsPainter old) => true;
}

/// Twinkling golden stars over the room.
class _TwinklePainter extends CustomPainter {
  _TwinklePainter({required this.phase, required this.opacity});

  final double phase;
  final double opacity;

  static final _spots = List.generate(14, (i) {
    final r = math.Random(i * 104729);
    return (r.nextDouble(), r.nextDouble() * 0.85, r.nextDouble());
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    for (final (x, y, off) in _spots) {
      final tw = (math.sin((phase * 6 + off) * 2 * math.pi) + 1) / 2;
      final c = Offset(x * size.width, y * size.height);
      final s = 3 + tw * 6;
      final star = Path()
        ..moveTo(c.dx, c.dy - s)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + s, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - s, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s);
      canvas.drawPath(
        star,
        Paint()..color = Color.fromRGBO(255, 223, 120, tw * opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_TwinklePainter old) => true;
}
