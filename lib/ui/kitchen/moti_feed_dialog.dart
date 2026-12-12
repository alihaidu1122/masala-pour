import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/game_config.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/audio/sound_service.dart';
import '../../core/haptics/haptics_service.dart';
import '../../core/kitchen/kitchen_controller.dart';
import '../../core/storage/save_service.dart';
import '../widgets/game_ui.dart';
import 'kitchen_art.dart';

/// Moti's daily treat. Once a day he asks to be fed; the player picks a
/// treat, watches him eat, and his "days in a row" grows. Purely for fun:
/// no coins, and nothing bad happens on a missed day.
class MotiFeedDialog extends ConsumerStatefulWidget {
  const MotiFeedDialog._();

  /// Opens the feeding dialog.
  static Future<void> show(BuildContext context) => showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: const Color(0xD9120428),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, _, _) => const MotiFeedDialog._(),
    transitionBuilder: (_, anim, _, child) => FadeTransition(
      opacity: anim,
      child: ScaleTransition(
        scale: Tween(
          begin: 0.92,
          end: 1.0,
        ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutBack)),
        child: child,
      ),
    ),
  );

  /// On the first app open of a day, Moti asks for his treat (once).
  static Future<void> maybeAsk(BuildContext context) async {
    final save = SaveService.instance;
    if (save.motiFedToday() || save.motiAskedToday()) return;
    await save.markMotiAsked();
    if (context.mounted) await show(context);
  }

  @override
  ConsumerState<MotiFeedDialog> createState() => _MotiFeedDialogState();
}

enum _Phase { asking, eating, happy }

class _MotiFeedDialogState extends ConsumerState<MotiFeedDialog>
    with TickerProviderStateMixin {
  _Phase _phase = _Phase.asking;
  String? _treat;
  int _streak = 0;
  late final AnimationController _eat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  bool get _calm => !loopingAnimationsEnabled(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_calm && !_ambient.isAnimating) _ambient.repeat();
  }

  @override
  void dispose() {
    _eat.dispose();
    _ambient.dispose();
    super.dispose();
  }

  /// Treats Moti can have: milk always, more as recipes are cooked.
  List<String> _treats(KitchenView view) => [
    KitchenArt.treat('aloo_paratha'),
    if (view.state.cooked.contains('aloo_paratha')) KitchenArt.treat('kheer'),
    if (view.state.cooked.contains('kheer')) KitchenArt.treat('biryani'),
  ];

  Future<void> _feed(String treat) async {
    ref.read(soundServiceProvider).playPour();
    ref.read(hapticsServiceProvider).tap();
    setState(() {
      _treat = treat;
      _phase = _Phase.eating;
    });
    final streak = await SaveService.instance.feedMoti();
    ref.read(analyticsServiceProvider).motiFed(streak: streak);
    if (_calm) {
      _eat.value = 1;
    } else {
      await _eat.forward(from: 0);
    }
    if (!mounted) return;
    ref.read(soundServiceProvider).playComplete();
    setState(() {
      _streak = streak;
      _phase = _Phase.happy;
    });
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(kitchenProvider);
    final hour = DateTime.now().hour;
    final greet = hour < 12
        ? 'Good morning!'
        : hour < 17
        ? 'Good afternoon!'
        : 'Good evening!';
    final (title, line) = switch (_phase) {
      _Phase.asking => (
        'Meow! $greet 🐾',
        'My tummy is rumbling… can you give me a treat?',
      ),
      _Phase.eating => ('Nom nom nom…', 'Moti is enjoying every bite!'),
      _Phase.happy => (
        'Purrr… thank you! 💛',
        _streak > 1
            ? 'You fed Moti $_streak days in a row. See you tomorrow!'
            : 'Moti is happy and full. See you tomorrow!',
      ),
    };
    return SafeArea(
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 22),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            decoration: BoxDecoration(
              color: GameConfig.panel,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: GameConfig.brandAccent, width: 2.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 230,
                    width: double.infinity,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_eat, _ambient]),
                      builder: (_, _) => _scene(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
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
                const SizedBox(height: 14),
                if (_phase == _Phase.asking) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final t in _treats(view))
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: _TreatButton(asset: t, onTap: () => _feed(t)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Later',
                      style: TextStyle(
                        color: Color(0xFFCDB8F0),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ] else if (_phase == _Phase.happy)
                  CandyButton(
                    label: 'Bye, Moti!',
                    height: 52,
                    fontSize: 20,
                    color: CandyColor.green,
                    onPressed: () => Navigator.of(context).pop(),
                  )
                else
                  const SizedBox(height: 52),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _scene() {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final t = _eat.value;
        final chew = (_ambient.value * 18).floor().isEven;
        final pose = switch (_phase) {
          _Phase.asking => KitchenArt.motiCurious,
          _Phase.eating =>
            t < 0.2
                ? KitchenArt.motiCurious
                : (chew ? KitchenArt.motiEat1 : KitchenArt.motiEat2),
          _Phase.happy => KitchenArt.motiHappy,
        };
        final slide = Curves.easeOutBack.transform((t / 0.2).clamp(0.0, 1.0));
        final left = (1 - ((t - 0.2) / 0.75).clamp(0.0, 1.0));
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: Image.asset(
                KitchenArt.background,
                fit: BoxFit.cover,
                alignment: const Alignment(-0.7, 0.8),
              ),
            ),
            const Positioned.fill(child: ColoredBox(color: Color(0x44200838))),
            Positioned(
              left: w * 0.08,
              bottom: 4 + (_phase == _Phase.eating && !chew ? 3.0 : 0.0),
              width: w * 0.56,
              height: h * 0.92,
              child: Image.asset(
                pose,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                gaplessPlayback: true,
              ),
            ),
            if (_phase == _Phase.eating && _treat != null)
              Positioned(
                left: w * (1.05 - 0.45 * slide),
                bottom: 8,
                width: w * 0.28 * (0.55 + 0.45 * left),
                child: Image.asset(_treat!),
              ),
            if (_phase == _Phase.asking)
              Positioned(
                right: w * 0.08,
                top: h * 0.16,
                child: Transform.translate(
                  offset: Offset(0, math.sin(_ambient.value * 2 * math.pi) * 4),
                  child: const Text('🍽️', style: TextStyle(fontSize: 44)),
                ),
              ),
            if (_phase != _Phase.asking)
              Positioned.fill(
                child: CustomPaint(
                  painter: _Hearts(
                    origin: Offset(w * 0.36, h * 0.3),
                    phase: _ambient.value,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TreatButton extends StatelessWidget {
  const _TreatButton({required this.asset, required this.onTap});
  final String asset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 78,
        height: 78,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4DC),
          shape: BoxShape.circle,
          border: Border.all(color: GameConfig.brandAccent, width: 3),
          boxShadow: const [BoxShadow(blurRadius: 8, color: Color(0x66000000))],
        ),
        child: Image.asset(asset, fit: BoxFit.contain),
      ),
    );
  }
}

class _Hearts extends CustomPainter {
  _Hearts({required this.origin, required this.phase});
  final Offset origin;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 5; i++) {
      final life = (phase * 3 + i / 5) % 1.0;
      final p = origin.translate(
        math.sin((life + i) * 5) * 16 + (i - 2) * 10,
        -life * 80,
      );
      final s = 7 + life * 6;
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
  bool shouldRepaint(_Hearts old) => true;
}
