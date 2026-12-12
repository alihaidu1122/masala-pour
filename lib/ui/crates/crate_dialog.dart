import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/game_config.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/audio/sound_service.dart';
import '../../core/crates/milestone_crates.dart';
import '../../core/haptics/haptics_service.dart';
import '../../core/storage/save_service.dart';
import '../../game/flame/jar_style.dart';
import '../widgets/game_ui.dart';
import 'jar_preview.dart';

/// Opens Moti's milestone crates one by one.
class CrateDialog extends ConsumerStatefulWidget {
  const CrateDialog._(this.levels);

  /// Crates to open, in level order.
  final List<int> levels;

  /// Crates earned but not yet opened.
  static List<int> pending() => MilestoneCrates.pending(
    levelsCompleted: SaveService.instance.levelsCompleted,
    opened: SaveService.instance.cratesOpened,
  );

  /// Shows every waiting crate. Returns once the player closes it.
  static Future<void> showPending(BuildContext context) async {
    final levels = pending();
    if (levels.isEmpty) return;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Crate',
      barrierColor: const Color(0xE6120428),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => CrateDialog._(levels),
      transitionBuilder: (_, anim, _, child) =>
          FadeTransition(opacity: anim, child: child),
    );
  }

  @override
  ConsumerState<CrateDialog> createState() => _CrateDialogState();
}

class _CrateDialogState extends ConsumerState<CrateDialog>
    with TickerProviderStateMixin {
  int _i = 0;
  bool _opened = false;
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  bool get _calm => !loopingAnimationsEnabled(context);
  int get _level => widget.levels[_i];
  int get _jarIndex => MilestoneCrates.rewards[_level]!;
  JarStyle get _style => JarStyle.chapters[_jarIndex];
  int get _left => widget.levels.length - _i - 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_calm) return;
    if (!_ambient.isAnimating) _ambient.repeat();
    if (!_shake.isAnimating && !_opened) _shake.repeat();
  }

  @override
  void dispose() {
    _shake.dispose();
    _reveal.dispose();
    _ambient.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_opened) return;
    // Save first, so an interrupted animation never loses the reward.
    await SaveService.instance.markCrateOpened(_level);
    ref
        .read(analyticsServiceProvider)
        .crateOpened(level: _level, reward: _style.name);
    ref.read(soundServiceProvider).playRiser();
    ref.read(hapticsServiceProvider).win();
    _shake.stop();
    setState(() => _opened = true);
    if (_calm) {
      _reveal.value = 1;
    } else {
      await _reveal.forward(from: 0);
    }
    if (mounted) ref.read(soundServiceProvider).playWin();
  }

  Future<void> _use() async {
    await SaveService.instance.setJarChoice(_jarIndex);
    ref.read(analyticsServiceProvider).jarChosen(_style.name);
    _next();
  }

  void _next() {
    if (_left == 0) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _i++;
      _opened = false;
      _reveal.value = 0;
    });
    if (!_calm) _shake.repeat();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedText(
                  _opened ? 'New jar!' : "Moti's Crate",
                  fontSize: 32,
                ),
                const SizedBox(height: 4),
                Text(
                  _opened
                      ? _style.name
                      : 'You reached level $_level! What could be inside?',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: GameConfig.brandAccent,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 300,
                  width: 300,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_shake, _reveal, _ambient]),
                    builder: (_, _) => _stage(),
                  ),
                ),
                const SizedBox(height: 10),
                if (!_opened) ...[
                  CandyButton(
                    label: 'Open',
                    height: 60,
                    fontSize: 24,
                    color: CandyColor.orange,
                    onPressed: _open,
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Later',
                      style: TextStyle(
                        color: Color(0xFFCDB8F0),
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ] else ...[
                  CandyButton(
                    label: 'Use this jar',
                    height: 56,
                    fontSize: 21,
                    color: CandyColor.green,
                    onPressed: _use,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _next,
                    child: Text(
                      _left > 0 ? 'Next crate ($_left more)' : 'Keep my jar',
                      style: const TextStyle(
                        color: Color(0xFFE5D6FF),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stage() {
    final r = Curves.easeOutBack.transform(_reveal.value.clamp(0.0, 1.0));
    final wobble = _opened
        ? 0.0
        : math.sin(_shake.value * math.pi * 6) *
              0.06 *
              (_shake.value < 0.5 ? 1 : 0);
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Light rays behind.
        Positioned.fill(
          child: Opacity(
            opacity: _opened ? _reveal.value : 0.35,
            child: CustomPaint(painter: _RaysPainter(turn: _ambient.value)),
          ),
        ),
        // Crate.
        Positioned(
          bottom: 20,
          child: Transform.rotate(
            angle: wobble,
            child: CustomPaint(
              size: const Size(170, 140),
              painter: _CratePainter(open: _reveal.value),
            ),
          ),
        ),
        // The jar rises out of the crate.
        if (_opened)
          Positioned(
            bottom: 50 + 80 * r,
            child: Opacity(
              opacity: _reveal.value.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.4 + 0.6 * r,
                child: JarPreview(style: _style, width: 46),
              ),
            ),
          ),
      ],
    );
  }
}

/// A wooden crate with gold bands and Moti's paw on the front; [open]
/// (0–1) lifts the lid away.
class _CratePainter extends CustomPainter {
  _CratePainter({required this.open});
  final double open;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, h * 0.3, w, h * 0.7),
      const Radius.circular(12),
    );
    canvas.drawRRect(
      body.shift(const Offset(0, 6)),
      Paint()..color = const Color(0x66000000),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB0703A), Color(0xFF7A4520)],
        ).createShader(body.outerRect),
    );
    // Planks.
    final plank = Paint()
      ..color = const Color(0x553A1C08)
      ..strokeWidth = 2;
    for (var i = 1; i < 3; i++) {
      final y = h * 0.3 + h * 0.7 * i / 3;
      canvas.drawLine(Offset(6, y), Offset(w - 6, y), plank);
    }
    // Gold bands.
    final gold = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFFE58A), Color(0xFFE0A42A), Color(0xFFFFE58A)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    for (final x in [w * 0.16, w * 0.84]) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(x, h * 0.65),
          width: 14,
          height: h * 0.7,
        ),
        gold,
      );
    }
    // Paw badge.
    final c = Offset(w / 2, h * 0.66);
    canvas.drawCircle(c, 24, gold);
    canvas.drawCircle(c, 20, Paint()..color = const Color(0xFF5A2A86));
    final paw = Paint()..color = const Color(0xFFFFE9A8);
    canvas.drawOval(
      Rect.fromCenter(center: c.translate(0, 5), width: 16, height: 13),
      paw,
    );
    for (final (dx, dy) in const [
      (-9.0, -4.0),
      (-3.5, -10.0),
      (3.5, -10.0),
      (9.0, -4.0),
    ]) {
      canvas.drawCircle(c.translate(dx, dy), 3.6, paw);
    }
    // Lid: slides up and tilts away as it opens.
    if (open >= 1) return;
    canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, 1 - open));
    canvas.translate(w / 2 + open * 90, h * 0.3 - open * 60);
    canvas.rotate(open * 0.8);
    final lid = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w + 10, height: h * 0.26),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      lid,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFC8884A), Color(0xFF8A5228)],
        ).createShader(lid.outerRect),
    );
    canvas.drawRect(
      Rect.fromCenter(center: Offset.zero, width: w + 10, height: 8),
      gold,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CratePainter old) => old.open != open;
}

class _RaysPainter extends CustomPainter {
  _RaysPainter({required this.turn});
  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.45);
    final paint = Paint()..color = const Color(0x33FFD86B);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(turn * 2 * math.pi);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final p = Path()
        ..moveTo(0, 0)
        ..lineTo(math.cos(a - 0.12) * 180, math.sin(a - 0.12) * 180)
        ..lineTo(math.cos(a + 0.12) * 180, math.sin(a + 0.12) * 180)
        ..close();
      canvas.drawPath(p, paint);
    }
    canvas.restore();
    canvas.drawCircle(
      c,
      90,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x66FFE28A), Color(0x00FFE28A)],
        ).createShader(Rect.fromCircle(center: c, radius: 90)),
    );
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.turn != turn;
}
