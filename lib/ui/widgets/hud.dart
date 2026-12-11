import 'package:flutter/material.dart';

import '../../config/asset_paths.dart';
import '../../config/game_config.dart';
import 'asset_icon.dart';
import '../../game/levels/adaptive_difficulty.dart';
import '../../game/levels/level.dart';
import 'game_ui.dart';
import 'level_banners.dart';
import 'spice_package.dart';

/// In-game HUD: level banner, move counter, settings, and the round action
/// buttons (undo, restart, +1 jar).
class GameHud extends StatelessWidget {
  /// Creates the HUD.
  const GameHud({
    super.key,
    required this.levelLabel,
    required this.moveCount,
    required this.undosLeft,
    required this.par,
    required this.canUndo,
    required this.canAddJar,
    required this.onUndo,
    required this.onRestart,
    required this.onAddJar,
    required this.onSettings,
    this.onHint,
    this.onHome,
    this.difficulty = LevelDifficulty.normal,
    this.compact = false,
    this.packageColors = const [],
    this.packedColors = const {},
    this.poursLeft,
    this.secondsLeft,
    this.order,
    this.orderStatus = OrderStatus.waiting,
    this.orderPoursLeft,
    this.orderPacked = const [],
  });

  /// Pours left on a HARD level with a limit; null when unlimited.
  final int? poursLeft;

  /// Seconds left on a timed level; null when there is no clock.
  final int? secondsLeft;

  /// Customer order on this level, if any.
  final CustomerOrder? order;

  /// Where the order stands.
  final OrderStatus orderStatus;

  /// Pours left before the customer leaves.
  final int? orderPoursLeft;

  /// Colours packed so far, in completion order.
  final List<int> orderPacked;

  /// Screens shorter than this (logical px, excluding system bars) use the
  /// compact HUD.
  static const double compactBelowHeight = 700;

  /// Whether a screen of [usableHeight] (without system bars) should use the
  /// compact HUD.
  static bool useCompact(double usableHeight) =>
      usableHeight < compactBelowHeight;

  /// Height the top bar needs below the safe-area top.
  static double topExtent({required bool compact, required bool spike}) =>
      compact ? (spike ? 148 : 124) : (spike ? 170 : 146);

  /// Height the bottom bar needs above the safe-area bottom.
  static double bottomExtent({required bool compact}) => compact ? 92 : 112;

  /// Smaller banner and buttons for short screens, leaving more room for the
  /// board.
  final bool compact;

  /// Display label ("12" or "Daily").
  final String levelLabel;
  final int moveCount;
  final int undosLeft;
  final int? par;
  final bool canUndo;
  final bool canAddJar;
  final VoidCallback onUndo;
  final VoidCallback onRestart;
  final VoidCallback onAddJar;
  final VoidCallback onSettings;

  /// Makes one correct pour (paid); null disables the button.
  final VoidCallback? onHint;
  final VoidCallback? onHome;

  /// Difficulty of the current level (colours the banner, adds a badge).
  final LevelDifficulty difficulty;

  /// Colors in this level that still need to be packed.
  final List<int> packageColors;

  /// Colors whose jars are currently complete.
  final Set<int> packedColors;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(12, compact ? 4 : 6, 12, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 60,
                child: onHome == null
                    ? null
                    : RoundIconButton(
                        size: compact ? 42 : 46,
                        tooltip: 'Home',
                        onPressed: onHome,
                        child: const Icon(
                          Icons.home_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
              ),
              Expanded(
                child: Column(
                  children: [
                    _LevelBanner(
                      levelLabel == 'Daily' ? 'Daily' : 'Level $levelLabel',
                      difficulty: difficulty,
                      compact: compact,
                    ),
                    if (difficulty != LevelDifficulty.normal) ...[
                      const SizedBox(height: 4),
                      DifficultyBadge(difficulty),
                    ],
                    SizedBox(height: compact ? 4 : 6),
                    if (secondsLeft != null)
                      TimerChip(secondsLeft: secondsLeft!)
                    else if (poursLeft != null)
                      PoursChip(poursLeft: poursLeft!)
                    else
                      _MovesChip(moveCount: moveCount, par: par),
                  ],
                ),
              ),
              SizedBox(
                width: 60,
                child: RoundIconButton(
                  size: compact ? 42 : 46,
                  tooltip: 'Settings',
                  onPressed: onSettings,
                  child: AssetIcon(
                    AssetPaths.settings,
                    size: compact ? 27 : 30,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (order != null)
          CustomerCard(
            order: order!,
            status: orderStatus,
            poursLeft: orderPoursLeft ?? 0,
            packed: orderPacked,
            compact: compact,
          )
        else if (packageColors.isNotEmpty)
          _PackageOrders(
            colors: packageColors,
            packedColors: packedColors,
            compact: compact,
          ),
        const Spacer(),
        // Wooden booster tray at the thumb.
        Container(
          margin: EdgeInsets.fromLTRB(14, 0, 14, compact ? 4 : 8),
          padding: EdgeInsets.fromLTRB(8, compact ? 6 : 8, 8, compact ? 2 : 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xE6603418), Color(0xE63A1C0C)],
            ),
            border: Border.all(color: const Color(0xFFE8A93A), width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x88000000),
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              RoundIconButton(
                tooltip: 'Undo',
                label: 'Undo',
                badge: undosLeft > 0 ? '$undosLeft' : 'AD',
                badgeColor: undosLeft > 0
                    ? const Color(0xFFFFC83D)
                    : const Color(0xFF2C8BF0),
                badgeTextColor: undosLeft > 0
                    ? const Color(0xFF4A2300)
                    : Colors.white,
                onPressed: canUndo ? onUndo : null,
                size: compact ? 46 : 54,
                child: AssetIcon(AssetPaths.undo, size: compact ? 30 : 36),
              ),
              RoundIconButton(
                tooltip: 'Restart',
                label: 'Restart',
                onPressed: onRestart,
                size: compact ? 46 : 54,
                child: AssetIcon(AssetPaths.restart, size: compact ? 30 : 36),
              ),
              RoundIconButton(
                tooltip: 'Hint',
                label: 'Hint',
                badge: 'AD',
                badgeColor: const Color(0xFF2C8BF0),
                onPressed: onHint,
                size: compact ? 46 : 54,
                child: AssetIcon(
                  AssetPaths.hint,
                  size: compact ? 30 : 36,
                  fallback: Icons.lightbulb_rounded,
                  fallbackColor: const Color(0xFFFFE066),
                ),
              ),
              RoundIconButton(
                tooltip: '+1 Jar',
                label: '+1 Jar',
                badge: 'AD',
                badgeColor: const Color(0xFF2C8BF0),
                onPressed: canAddJar ? onAddJar : null,
                size: compact ? 46 : 54,
                child: AssetIcon(AssetPaths.addJar, size: compact ? 30 : 36),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PackageOrders extends StatelessWidget {
  const _PackageOrders({
    required this.colors,
    required this.packedColors,
    required this.compact,
  });

  final List<int> colors;
  final Set<int> packedColors;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final pending = colors
        .where((color) => !packedColors.contains(color))
        .toList();
    final active = pending.isEmpty ? null : pending.first;
    return Container(
      height: compact ? 44 : 48,
      margin: EdgeInsets.fromLTRB(12, compact ? 4 : 6, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0x66210B38),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.17)),
      ),
      child: Row(
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                active == null ? 'ALL PACKED' : 'PACK NEXT',
                style: TextStyle(
                  color: GameConfig.textMuted,
                  fontSize: compact ? 8 : 9,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.25),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: Text(
                  active == null
                      ? 'Great work!'
                      : GameConfig.spiceById(active).name,
                  key: ValueKey(active),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: GameConfig.textLight,
                    fontSize: compact ? 11 : 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 5),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutBack,
              ),
              child: child,
            ),
            child: active == null
                ? SizedBox(
                    width: compact ? 30 : 34,
                    key: const ValueKey('done'),
                  )
                : SpicePackageIcon(
                    key: ValueKey('active-$active'),
                    colorId: active,
                    size: compact ? 30 : 34,
                  ),
          ),
          const SizedBox(width: 7),
          Container(width: 1, height: 26, color: Colors.white24),
          const SizedBox(width: 6),
          Expanded(
            child: SizedBox(
              height: 36,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final color in pending.skip(1))
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: SpicePackageIcon(
                          key: ValueKey('queued-$color'),
                          colorId: color,
                          size: compact ? 25 : 29,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '${packedColors.length}/${colors.length}',
            style: TextStyle(
              color: GameConfig.textMuted,
              fontSize: compact ? 9 : 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelBanner extends StatelessWidget {
  const _LevelBanner(
    this.text, {
    required this.difficulty,
    this.compact = false,
  });
  final String text;
  final LevelDifficulty difficulty;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 18 : 22,
        vertical: compact ? 3 : 6,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: difficulty.colors,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.6),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(color: difficulty.edge, offset: const Offset(0, 3)),
          const BoxShadow(
            color: Color(0x66000000),
            blurRadius: 8,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: OutlinedText(
        text,
        fontSize: compact ? 19 : 22,
        strokeColor: difficulty.edge,
      ),
    );
  }
}

class _MovesChip extends StatelessWidget {
  const _MovesChip({required this.moveCount, required this.par});
  final int moveCount;
  final int? par;

  @override
  Widget build(BuildContext context) {
    final overPar = par != null && moveCount > par!;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0x66000000),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: overPar
              ? const Color(0x66FF8A80)
              : GameConfig.brandAccent.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.swap_vert_rounded,
            size: 16,
            color: GameConfig.textMuted,
          ),
          const SizedBox(width: 4),
          // Shrinks instead of overflowing on narrow screens / long text.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: Text(
                  par != null ? 'Moves $moveCount / $par' : 'Moves $moveCount',
                  key: ValueKey(moveCount),
                  style: const TextStyle(
                    color: GameConfig.textLight,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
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

/// "1:05" style clock text.
String formatClock(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Clock on a timed level: calm, orange under 20 s, red and pulsing under
/// 10 s.
class TimerChip extends StatefulWidget {
  /// Creates the chip.
  const TimerChip({super.key, required this.secondsLeft});

  final int secondsLeft;

  @override
  State<TimerChip> createState() => _TimerChipState();
}

class _TimerChipState extends State<TimerChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );

  @override
  void didUpdateWidget(TimerChip old) {
    super.didUpdateWidget(old);
    final urgent = widget.secondsLeft <= 10 && widget.secondsLeft > 0;
    if (urgent && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!urgent && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.secondsLeft;
    final Color fill;
    final Color edge;
    if (n <= 10) {
      fill = const Color(0xFFE5483B);
      edge = const Color(0xFFFFB3AA);
    } else if (n <= 20) {
      fill = const Color(0xFFFF8F1F);
      edge = const Color(0xFFFFD39B);
    } else {
      fill = const Color(0xFF2A6FDB);
      edge = const Color(0xFF9ED8FF);
    }
    return ScaleTransition(
      scale: Tween(
        begin: 1.0,
        end: 1.1,
      ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: edge, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.timer_rounded, size: 16, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              formatClock(n),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pours left on a HARD level: calm gold, orange in the last 10, red and
/// pulsing in the last 3.
class PoursChip extends StatefulWidget {
  /// Creates the chip.
  const PoursChip({super.key, required this.poursLeft});

  final int poursLeft;

  @override
  State<PoursChip> createState() => _PoursChipState();
}

class _PoursChipState extends State<PoursChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void didUpdateWidget(PoursChip old) {
    super.didUpdateWidget(old);
    final urgent = widget.poursLeft <= 3 && widget.poursLeft > 0;
    if (urgent && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!urgent && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.poursLeft;
    final Color fill;
    final Color edge;
    if (n <= 3) {
      fill = const Color(0xFFE5483B);
      edge = const Color(0xFFFFB3AA);
    } else if (n <= 10) {
      fill = const Color(0xFFFF8F1F);
      edge = const Color(0xFFFFD39B);
    } else {
      fill = const Color(0x66000000);
      edge = GameConfig.brandAccent.withValues(alpha: 0.5);
    }
    return ScaleTransition(
      scale: Tween(
        begin: 1.0,
        end: 1.1,
      ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: edge, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.water_drop_rounded, size: 15, color: Colors.white),
            const SizedBox(width: 4),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Text(
                n == 1 ? '1 pour left' : '$n pours left',
                key: ValueKey(n),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A market customer asking for two spices in order, with a patience bar.
class CustomerCard extends StatelessWidget {
  /// Creates the card.
  const CustomerCard({
    super.key,
    required this.order,
    required this.status,
    required this.poursLeft,
    required this.packed,
    this.compact = false,
  });

  final CustomerOrder order;
  final OrderStatus status;
  final int poursLeft;
  final List<int> packed;
  final bool compact;

  int get _done {
    var next = 0;
    for (final c in packed) {
      if (next < order.wants.length && c == order.wants[next]) next++;
    }
    return next;
  }

  @override
  Widget build(BuildContext context) {
    final share = order.patience <= 0
        ? 0.0
        : (poursLeft / order.patience).clamp(0.0, 1.0);
    final mood = switch (status) {
      OrderStatus.fulfilled => _Mood.happy,
      OrderStatus.left => _Mood.gone,
      OrderStatus.waiting => share < 0.3 ? _Mood.worried : _Mood.calm,
    };
    final barColor = share < 0.3
        ? const Color(0xFFE5483B)
        : share < 0.6
        ? const Color(0xFFFF9A2E)
        : const Color(0xFF7BE05A);
    final done = _done;
    final title = switch (status) {
      OrderStatus.fulfilled => 'Thank you! +${CustomerOrder.bonusCoins}',
      OrderStatus.left => 'The customer left',
      OrderStatus.waiting => 'Customer order',
    };
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 400),
      opacity: status == OrderStatus.left ? 0.6 : 1,
      child: Container(
        height: compact ? 48 : 54,
        margin: EdgeInsets.fromLTRB(12, compact ? 4 : 6, 12, 0),
        padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xCC4A2410), Color(0xCC2A1238)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: status == OrderStatus.fulfilled
                ? const Color(0xFF8CF5C8)
                : const Color(0x88E8A93A),
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: compact ? 38 : 44,
              height: compact ? 38 : 44,
              child: CustomPaint(
                painter: _CustomerPainter(
                  mood: mood,
                  turban: GameConfig.spiceById(order.wants.first).color,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: status == OrderStatus.fulfilled
                          ? const Color(0xFF8CF5C8)
                          : GameConfig.textLight,
                      fontSize: compact ? 11 : 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (status == OrderStatus.waiting)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 6,
                        child: Stack(
                          children: [
                            Container(color: const Color(0x55000000)),
                            AnimatedFractionallySizedBox(
                              duration: const Duration(milliseconds: 300),
                              widthFactor: share,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                color: barColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Text(
                      status == OrderStatus.fulfilled
                          ? 'Packed in time'
                          : 'Pack in order next time',
                      style: TextStyle(
                        color: GameConfig.textMuted,
                        fontSize: compact ? 10 : 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            for (var i = 0; i < order.wants.length; i++) ...[
              if (i > 0)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 2),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white70,
                    size: 14,
                  ),
                ),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  SpicePackageIcon(
                    colorId: order.wants[i],
                    size: compact ? 28 : 32,
                  ),
                  if (i < done)
                    const Positioned(
                      right: -4,
                      bottom: -2,
                      child: Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF7BE05A),
                        size: 16,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _Mood { calm, worried, happy, gone }

class _CustomerPainter extends CustomPainter {
  _CustomerPainter({required this.mood, required this.turban});

  final _Mood mood;
  final Color turban;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final c = Offset(w / 2, size.height * 0.58);
    final r = w * 0.32;
    final skin = Paint()..color = const Color(0xFFC98A5A);
    // Shoulders.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(c.dx, size.height * 1.02),
        width: w * 0.9,
        height: w * 0.5,
      ),
      Paint()..color = const Color(0xFF6B3FA0),
    );
    canvas.drawCircle(c, r, skin);
    // Turban in the first wanted spice's colour.
    final t = Path()
      ..moveTo(c.dx - r * 1.08, c.dy - r * 0.2)
      ..quadraticBezierTo(c.dx - r * 1.1, c.dy - r * 1.55, c.dx, c.dy - r * 1.5)
      ..quadraticBezierTo(
        c.dx + r * 1.1,
        c.dy - r * 1.55,
        c.dx + r * 1.08,
        c.dy - r * 0.2,
      )
      ..quadraticBezierTo(
        c.dx,
        c.dy - r * 0.55,
        c.dx - r * 1.08,
        c.dy - r * 0.2,
      );
    canvas.drawPath(t, Paint()..color = turban);
    canvas.drawCircle(
      Offset(c.dx, c.dy - r * 0.62),
      r * 0.16,
      Paint()..color = const Color(0xFFFFE08A),
    );
    final ink = Paint()
      ..color = const Color(0xFF2A0F00)
      ..strokeWidth = r * 0.14
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final eyeY = c.dy + r * 0.05;
    if (mood == _Mood.happy) {
      for (final dx in [-0.38, 0.38]) {
        canvas.drawArc(
          Rect.fromCircle(
            center: Offset(c.dx + r * dx, eyeY),
            radius: r * 0.14,
          ),
          3.4,
          2.6,
          false,
          ink,
        );
      }
    } else {
      for (final dx in [-0.38, 0.38]) {
        canvas.drawCircle(
          Offset(c.dx + r * dx, eyeY),
          r * 0.1,
          Paint()..color = const Color(0xFF2A0F00),
        );
      }
    }
    final mouth = Rect.fromCenter(
      center: Offset(c.dx, c.dy + r * 0.48),
      width: r * 0.7,
      height: r * 0.4,
    );
    switch (mood) {
      case _Mood.happy:
      case _Mood.calm:
        canvas.drawArc(mouth, 0.3, 2.5, false, ink);
      case _Mood.worried:
        canvas.drawLine(
          Offset(mouth.left, mouth.center.dy),
          Offset(mouth.right, mouth.center.dy - r * 0.08),
          ink,
        );
      case _Mood.gone:
        canvas.drawArc(mouth.shift(Offset(0, r * 0.2)), 3.6, 2.2, false, ink);
    }
  }

  @override
  bool shouldRepaint(_CustomerPainter old) =>
      old.mood != mood || old.turban != turban;
}
