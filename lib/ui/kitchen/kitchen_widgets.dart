import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../../config/game_config.dart';
import '../../core/kitchen/kitchen_controller.dart';
import '../widgets/game_ui.dart';
import '../../core/storage/save_service.dart';
import 'kitchen_art.dart';
import 'moti_feed_dialog.dart';

/// Round home-screen button into Dadi's Kitchen. Hidden until the kitchen
/// unlocks (or when Remote Config switches it off). A dot shows when there
/// is something to do: an ingredient you can afford, or a dish to cook.
class KitchenHomeButton extends ConsumerWidget {
  /// Creates the button.
  const KitchenHomeButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(kitchenProvider);
    if (!view.visible) return const SizedBox.shrink();
    final r = view.currentRecipe;
    final next = view.nextIngredient;
    final todo =
        r != null &&
        (view.readyToCook(r) || (next != null && view.coins >= next.price));
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Semantics(
          button: true,
          label: "Dadi's Kitchen",
          child: GestureDetector(
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.kitchen),
            child: Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(blurRadius: 8, color: Color(0x66000000))],
              ),
              child: Image.asset(KitchenArt.icon, fit: BoxFit.contain),
            ),
          ),
        ),
        if (todo)
          Positioned(
            right: 0,
            top: 0,
            child: Pulsing(
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: const Color(0xFFE53935),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Thin strip on the win screen: how close the next ingredient is.
/// Shows nothing until the kitchen is unlocked.
class KitchenWinStrip extends ConsumerWidget {
  /// Creates the strip.
  const KitchenWinStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(kitchenProvider);
    final r = view.currentRecipe;
    if (!view.visible || r == null) return const SizedBox.shrink();
    final ready = view.readyToCook(r);
    final next = view.nextIngredient;
    final String text;
    final double progress;
    if (ready) {
      text = '${r.name} is ready to cook!';
      progress = 1;
    } else if (next == null) {
      return const SizedBox.shrink();
    } else if (view.coins >= next.price) {
      text = 'You can buy ${next.name} for Dadi!';
      progress = 1;
    } else {
      text = '${next.price - view.coins} coins to ${next.name}';
      progress = view.coins / next.price;
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
      decoration: BoxDecoration(
        color: const Color(0x55000000),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x66FFD36B)),
      ),
      child: Row(
        children: [
          Image.asset(
            next == null || ready
                ? KitchenArt.dish(r.id)
                : KitchenArt.ingredient(next.id),
            width: 34,
            height: 34,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: GameConfig.textLight,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0, 1).toDouble(),
                    minHeight: 6,
                    backgroundColor: const Color(0x33FFFFFF),
                    color: progress >= 1
                        ? const Color(0xFF8CF5C8)
                        : GameConfig.brandAccent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Moti: breathes, blinks now and then, and smiles when tapped.
class MotiSprite extends StatefulWidget {
  /// Creates Moti.
  const MotiSprite({super.key, this.onTap});

  /// Called when Moti is tapped (after his happy hop starts).
  final VoidCallback? onTap;

  @override
  State<MotiSprite> createState() => _MotiSpriteState();
}

class _MotiSpriteState extends State<MotiSprite> with TickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  Timer? _blinkTimer, _back;
  bool _blink = false, _happy = false;

  bool get _calm => !loopingAnimationsEnabled(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_calm) {
      _breath.stop();
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
    if (_calm) return;
    _blinkTimer ??= Timer.periodic(const Duration(milliseconds: 3800), (_) {
      if (!mounted || _happy) return;
      setState(() => _blink = true);
      Future<void>.delayed(const Duration(milliseconds: 170), () {
        if (mounted) setState(() => _blink = false);
      });
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _back?.cancel();
    _breath.dispose();
    _hop.dispose();
    super.dispose();
  }

  void _pet() {
    widget.onTap?.call();
    setState(() => _happy = true);
    if (!_calm) _hop.forward(from: 0);
    _back?.cancel();
    _back = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => _happy = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pose = _happy
        ? KitchenArt.motiHappy
        : (_blink ? KitchenArt.motiBlink : KitchenArt.motiIdle);
    return Semantics(
      label: 'Moti the kitten',
      button: true,
      child: GestureDetector(
        onTap: _pet,
        child: AnimatedBuilder(
          animation: Listenable.merge([_breath, _hop]),
          builder: (context, child) {
            final b = Curves.easeInOut.transform(_breath.value);
            final hop = _hop.isAnimating
                ? -12 * (1 - (2 * _hop.value - 1).abs())
                : 0.0;
            return Transform.translate(
              offset: Offset(0, hop),
              child: Transform(
                alignment: Alignment.bottomCenter,
                transform: Matrix4.diagonal3Values(
                  1 + 0.006 * b,
                  1 + 0.018 * b,
                  1,
                ),
                child: child,
              ),
            );
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Soft contact shadow so he sits on the floor.
              Positioned(
                left: 0,
                right: 0,
                bottom: -4,
                child: FractionallySizedBox(
                  widthFactor: 0.75,
                  child: Container(
                    height: 14,
                    decoration: const BoxDecoration(
                      gradient: RadialGradient(
                        colors: [Color(0x55301808), Color(0x00301808)],
                      ),
                      borderRadius: BorderRadius.all(Radius.circular(40)),
                    ),
                  ),
                ),
              ),
              Image.asset(pose, fit: BoxFit.contain, gaplessPlayback: true),
            ],
          ),
        ),
      ),
    );
  }
}

/// Home-screen card into Dadi's Kitchen: the dish being gathered, its
/// ingredients (ticked when bought) and what to do next. Hidden until the
/// kitchen unlocks.
class KitchenHomeCard extends ConsumerWidget {
  /// Creates the card.
  const KitchenHomeCard({super.key, this.compact = false});

  /// Smaller version for short screens.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(kitchenProvider);
    if (!view.visible) return const SizedBox.shrink();
    final r = view.currentRecipe;
    final next = view.nextIngredient;
    final ready = r != null && view.readyToCook(r);
    final canBuy = next != null && view.coins >= next.price;
    final String line;
    if (r == null) {
      line = 'Every recipe cooked! Visit Moti';
    } else if (ready) {
      line = '${r.name} is ready to cook!';
    } else if (canBuy) {
      line = 'Buy ${next.name} for ${r.name}';
    } else if (next != null) {
      line = '${next.price - view.coins} coins to ${next.name}';
    } else {
      line = r.name;
    }
    final size = compact ? 30.0 : 36.0;
    if (compact) return _slim(context, line, ready || canBuy);
    return Semantics(
      button: true,
      label: "Dadi's Kitchen. $line",
      child: GestureDetector(
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.kitchen),
        child: Container(
          padding: EdgeInsets.fromLTRB(8, compact ? 6 : 8, 12, compact ? 6 : 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFF3D6), Color(0xFFF6DDB0)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFE0A93B), width: 2.5),
            boxShadow: const [
              BoxShadow(
                blurRadius: 10,
                offset: Offset(0, 4),
                color: Color(0x66000000),
              ),
            ],
          ),
          child: Row(
            children: [
              Image.asset(
                KitchenArt.icon,
                width: compact ? 50 : 58,
                height: compact ? 50 : 58,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      "Dadi's Kitchen",
                      style: TextStyle(
                        color: Color(0xFF5A2A0C),
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ready || canBuy
                            ? const Color(0xFF2E7D32)
                            : const Color(0xFF8A5A2B),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (r != null && !compact) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          for (final i in r.ingredients)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: _MiniIngredient(
                                path: KitchenArt.ingredient(i.id),
                                owned: view.state.owns(i.id),
                                size: size * 0.75,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (r != null)
                Image.asset(
                  KitchenArt.dish(r.id),
                  width: size + 8,
                  height: size + 8,
                ),
              const SizedBox(width: 4),
              if (ready || canBuy)
                Pulsing(
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE53935),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF8A5A2B),
                  size: 26,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// One-line version for short screens.
  Widget _slim(BuildContext context, String line, bool todo) {
    return Semantics(
      button: true,
      label: "Dadi's Kitchen. $line",
      child: GestureDetector(
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.kitchen),
        child: Container(
          height: 46,
          padding: const EdgeInsets.fromLTRB(4, 2, 12, 2),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFF3D6), Color(0xFFF6DDB0)],
            ),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: const Color(0xFFE0A93B), width: 2),
          ),
          child: Row(
            children: [
              Image.asset(KitchenArt.icon, width: 40, height: 40),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: "Dadi's Kitchen  ",
                        style: TextStyle(color: Color(0xFF5A2A0C)),
                      ),
                      TextSpan(
                        text: line,
                        style: TextStyle(
                          color: todo
                              ? const Color(0xFF2E7D32)
                              : const Color(0xFF8A5A2B),
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (todo)
                Pulsing(
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE53935),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF8A5A2B),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniIngredient extends StatelessWidget {
  const _MiniIngredient({
    required this.path,
    required this.owned,
    required this.size,
  });

  final String path;
  final bool owned;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: owned ? const Color(0xFFFFE08A) : const Color(0x22000000),
        border: Border.all(
          color: owned ? const Color(0xFF3FAE2A) : const Color(0x33000000),
          width: 1.5,
        ),
      ),
      child: Opacity(opacity: owned ? 1 : 0.4, child: Image.asset(path)),
    );
  }
}

/// Faint painted kitchen behind a menu screen, under a purple wash so the
/// game's colours and text stay readable.
class KitchenBackdrop extends StatelessWidget {
  /// Creates the backdrop.
  const KitchenBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            KitchenArt.background,
            fit: BoxFit.cover,
            alignment: const Alignment(0, 0.4),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.35, 0.7, 1],
                colors: [
                  Color(0xE63B0F6B),
                  Color(0x993B0F6B),
                  Color(0xCC2A0D4D),
                  Color(0xF21A0633),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What Moti says on the home screen: a friendly nudge toward the next
/// step in Dadi's Kitchen (never a guilt trip).
String motiLine(KitchenView view) {
  if (!view.visible) {
    return 'Meow! Help Dadi sort her spices. '
        'Her kitchen opens after level ${view.catalog.unlockLevel}!';
  }
  final r = view.currentRecipe;
  if (r == null) return 'Thank you for my little house! 💛';
  final next = view.nextIngredient;
  if (view.readyToCook(r)) {
    return "I can smell it already! Let's cook ${r.name}! 🐾";
  }
  if (next == null) return 'Dadi is making ${r.name}! 🐾';
  if (view.coins >= next.price) {
    return 'Dadi needs ${next.name} for ${r.name}. Can you bring it? 🐾';
  }
  return 'Win a level to earn coins for ${next.name}! 🐾';
}

/// Moti with a speech bubble. The bubble pops up when the screen opens and
/// whenever Moti is tapped; tapping it opens the kitchen.
class MotiGreeter extends ConsumerStatefulWidget {
  /// Creates the greeter. [width] is Moti's width.
  const MotiGreeter({super.key, required this.width});

  /// Moti's width.
  final double width;

  @override
  ConsumerState<MotiGreeter> createState() => _MotiGreeterState();
}

class _MotiGreeterState extends ConsumerState<MotiGreeter> {
  bool _show = false;
  Timer? _in, _out;

  @override
  void initState() {
    super.initState();
    _in = Timer(const Duration(milliseconds: 900), _say);
  }

  void _say() {
    if (!mounted) return;
    setState(() => _show = true);
    _out?.cancel();
    _out = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _show = false);
    });
  }

  @override
  void dispose() {
    _in?.cancel();
    _out?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(kitchenProvider);
    final hungry = !SaveService.instance.motiFedToday();
    final line = hungry
        ? "Meow! I'm hungry. Tap me for a treat! 🐟"
        : motiLine(view);
    void open() {
      if (hungry) {
        MotiFeedDialog.show(context).then((_) {
          if (mounted) setState(() {});
        });
      } else if (view.visible) {
        Navigator.of(context).pushNamed(AppRoutes.kitchen);
      }
    }

    return SizedBox(
      width: widget.width,
      height: widget.width * 1.05,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: MotiSprite(
              onTap: () {
                _say();
                if (hungry) open();
              },
            ),
          ),
          Positioned(
            right: widget.width * 0.55,
            bottom: widget.width * 0.82,
            width: 200,
            child: IgnorePointer(
              ignoring: !_show,
              child: AnimatedScale(
                scale: _show ? 1 : 0.6,
                alignment: Alignment.bottomRight,
                curve: Curves.easeOutBack,
                duration: const Duration(milliseconds: 280),
                child: AnimatedOpacity(
                  opacity: _show ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: GestureDetector(
                    onTap: open,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
                      decoration: BoxDecoration(
                        color: const Color(0xF7FFF8E7),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                          bottomLeft: Radius.circular(16),
                          bottomRight: Radius.circular(4),
                        ),
                        border: Border.all(color: const Color(0xFFE2C48A)),
                        boxShadow: const [
                          BoxShadow(blurRadius: 10, color: Color(0x66000000)),
                        ],
                      ),
                      child: Text(
                        line,
                        style: const TextStyle(
                          color: Color(0xFF4A2A10),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dadi standing in her kitchen: breathes gently, and laughs when tapped.
class DadiFigure extends StatefulWidget {
  /// Creates Dadi. [cooking] shows her stirring the pot instead.
  const DadiFigure({super.key, this.cooking = false, this.onTap});

  /// Shows the stirring pose (when a dish is ready to cook).
  final bool cooking;

  /// Called when Dadi is tapped.
  final VoidCallback? onTap;

  @override
  State<DadiFigure> createState() => _DadiFigureState();
}

class _DadiFigureState extends State<DadiFigure>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );
  Timer? _back;
  bool _laugh = false;

  bool get _calm => !loopingAnimationsEnabled(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_calm) {
      _breath.stop();
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _back?.cancel();
    _breath.dispose();
    super.dispose();
  }

  void _tap() {
    widget.onTap?.call();
    setState(() => _laugh = true);
    _back?.cancel();
    _back = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _laugh = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pose = _laugh
        ? KitchenArt.dadiLaugh
        : widget.cooking
        ? KitchenArt.dadiCook
        : KitchenArt.dadi;
    return GestureDetector(
      onTap: _tap,
      child: AnimatedBuilder(
        animation: _breath,
        builder: (_, child) {
          final t = Curves.easeInOut.transform(_breath.value);
          return Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..scaleByDouble(1 + 0.008 * t, 1 + 0.016 * t, 1, 1)
              ..rotateZ(widget.cooking ? (t - 0.5) * 0.03 : 0),
            child: child,
          );
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: Image.asset(
            pose,
            key: ValueKey(pose),
            fit: BoxFit.contain,
            alignment: Alignment.bottomCenter,
          ),
        ),
      ),
    );
  }
}
