import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../../config/asset_paths.dart';
import '../../config/game_config.dart';
import '../../core/audio/sound_service.dart';
import '../../core/haptics/haptics_service.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/storage/progress_provider.dart';
import '../../core/crates/milestone_crates.dart';
import '../../core/storage/save_service.dart';
import '../../game/levels/adaptive_difficulty.dart';
import '../../game/levels/level.dart';
import '../../game/levels/level_generator_core.dart';
import '../widgets/game_ui.dart';

/// The Spice Route: each chapter is a winding road of 25 levels through its
/// own colours, ending in a chest. Opens centred on the current level.
class LevelSelectScreen extends ConsumerStatefulWidget {
  /// Creates the level map.
  const LevelSelectScreen({super.key});

  @override
  ConsumerState<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends ConsumerState<LevelSelectScreen> {
  ScrollController? _scroll;

  ScrollController _controllerFor(double viewport, int current) {
    if (_scroll != null) return _scroll!;
    final y = _ChapterRoute.levelCenterY(current);
    return _scroll = ScrollController(
      initialScrollOffset: math.max(0, y - viewport * 0.45),
    );
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  void _open(int level) {
    ref.read(soundServiceProvider).playTap();
    ref.read(hapticsServiceProvider).tap();
    Navigator.of(context).pushNamed(AppRoutes.game, arguments: level);
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final notifier = ref.read(progressProvider.notifier);
    final current = progress.currentLevel;
    final chests = SaveService.instance.chestsClaimed;
    const perChapter = GameConfig.levelsPerChapter;
    final chapterCount = (GameConfig.totalLevels / perChapter).ceil();
    final totalStars = [
      for (var l = 1; l < current && l <= GameConfig.totalLevels; l++)
        notifier.starsFor(l),
    ].fold(0, (a, b) => a + b);

    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 16, 6),
                child: Row(
                  children: [
                    const BackButton(color: Colors.white),
                    const Expanded(
                      child: Center(
                        child: OutlinedText('Spice Route', fontSize: 26),
                      ),
                    ),
                    _StarTotal(stars: totalStars),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => ListView.builder(
                    controller: _controllerFor(box.maxHeight, current),
                    itemExtent: _ChapterRoute.height,
                    itemCount: chapterCount,
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.paddingOf(context).bottom + 24,
                    ),
                    itemBuilder: (context, c) => _ChapterRoute(
                      index: c,
                      current: current,
                      starsFor: notifier.starsFor,
                      chestOpen: chests.contains(c),
                      onOpen: _open,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StarTotal extends StatelessWidget {
  const _StarTotal({required this.stars});
  final int stars;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 3, 10, 3),
      decoration: BoxDecoration(
        color: const Color(0x55000000),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x88FFD36B)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(AssetPaths.starOn, width: 20, height: 20, cacheWidth: 60),
          const SizedBox(width: 4),
          Text(
            '$stars',
            style: const TextStyle(
              color: GameConfig.brandAccent,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

/// One chapter: header card, a winding road of level stops, and a chest.
class _ChapterRoute extends StatelessWidget {
  const _ChapterRoute({
    required this.index,
    required this.current,
    required this.starsFor,
    required this.chestOpen,
    required this.onOpen,
  });

  static const double headerH = 84;
  static const double rowH = 84;
  static const double chestH = 110;
  static const double height =
      headerH + GameConfig.levelsPerChapter * rowH + chestH;

  /// Scroll offset of [level]'s stop centre from the top of the list.
  static double levelCenterY(int level) {
    final i = (level - 1).clamp(0, GameConfig.totalLevels - 1);
    final chapter = i ~/ GameConfig.levelsPerChapter;
    final row = i % GameConfig.levelsPerChapter;
    return chapter * height + headerH + row * rowH + rowH / 2;
  }

  /// Horizontal position (0–1) of stop [row]: a gentle S-curve.
  static double xFor(int row, int chapter) =>
      0.5 + 0.3 * math.sin(row * 0.78 + chapter * 1.7);

  final int index;
  final int current;
  final int Function(int level) starsFor;
  final bool chestOpen;
  final void Function(int level) onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = GameConfig.chapters[index % GameConfig.chapters.length];
    const per = GameConfig.levelsPerChapter;
    final first = index * per + 1;
    final unlocked = GameConfig.unlockAllLevels || first <= current;
    final done = (current - first).clamp(0, per);
    final stars = [
      for (var l = first; l < first + per && l < current; l++) starsFor(l),
    ].fold(0, (a, b) => a + b);

    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final points = [
          for (var r = 0; r < per; r++)
            Offset(w * xFor(r, index), headerH + r * rowH + rowH / 2),
          Offset(w * 0.5, headerH + per * rowH + chestH * 0.45),
        ];
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Chapter backdrop in its own colours.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      theme.top.withValues(alpha: 0.55),
                      theme.bottom.withValues(alpha: 0.35),
                      Colors.transparent,
                    ],
                    stops: const [0, 0.55, 1],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _RoadPainter(
                  points: points,
                  doneUpTo: unlocked ? done : -1,
                  glow: theme.glow,
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              top: 14,
              height: headerH - 24,
              child: _ChapterCard(
                index: index,
                name: theme.name,
                colors: [theme.glow, theme.top],
                unlocked: unlocked,
                done: done,
                stars: stars,
              ),
            ),
            for (var r = 0; r < per; r++)
              Positioned(
                left: points[r].dx - _Stop.size / 2,
                top: points[r].dy - _Stop.size / 2,
                width: _Stop.size,
                height: _Stop.size + 18,
                child: _Stop(
                  level: first + r,
                  current: current,
                  stars: first + r < current ? starsFor(first + r) : 0,
                  onOpen: onOpen,
                ),
              ),
            Positioned(
              left: points.last.dx - 36,
              top: points.last.dy - 30,
              width: 72,
              height: 72,
              child: _Chest(open: chestOpen, reachable: done >= per),
            ),
          ],
        );
      },
    );
  }
}

class _ChapterCard extends StatelessWidget {
  const _ChapterCard({
    required this.index,
    required this.name,
    required this.colors,
    required this.unlocked,
    required this.done,
    required this.stars,
  });

  final int index;
  final String name;
  final List<Color> colors;
  final bool unlocked;
  final int done;
  final int stars;

  @override
  Widget build(BuildContext context) {
    const per = GameConfig.levelsPerChapter;
    return Opacity(
      opacity: unlocked ? 1 : 0.6,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(colors: colors),
          border: Border.all(color: const Color(0x99FFE7B0), width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 10,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'CHAPTER ${index + 1}',
                    style: const TextStyle(
                      color: Color(0xCCFFFFFF),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                  OutlinedText(
                    name,
                    fontSize: 19,
                    strokeWidth: 3,
                    textAlign: TextAlign.start,
                  ),
                ],
              ),
            ),
            if (!unlocked)
              const Icon(Icons.lock_rounded, color: Colors.white70, size: 22)
            else
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$done / $per',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '★ $stars / ${per * 3}',
                    style: const TextStyle(
                      color: Color(0xFFFFE08A),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// One stop on the road.
class _Stop extends ConsumerWidget {
  const _Stop({
    required this.level,
    required this.current,
    required this.stars,
    required this.onOpen,
  });

  static const double size = 58;

  final int level;
  final int current;
  final int stars;
  final void Function(int level) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsTimed = ref.watch(
      settingsControllerProvider.select((s) => s.timedLevels),
    );
    final unlocked = GameConfig.unlockAllLevels || level <= current;
    final isCurrent = level == current;
    final difficulty = level <= 5
        ? LevelDifficulty.normal
        : LevelGenSpec.forLevel(level).difficulty;
    final hard = difficulty != LevelDifficulty.normal;
    final timed =
        settingsTimed && AdaptiveDifficulty.isTimedId(level, difficulty);

    final List<Color> fill;
    final Color edge;
    if (isCurrent) {
      fill = const [Color(0xFF8EF06A), Color(0xFF3CB22E)];
      edge = const Color(0xFF1E6B14);
    } else if (unlocked) {
      fill = const [Color(0xFFFFD75E), Color(0xFFFF9A2E)];
      edge = const Color(0xFFB4530A);
    } else {
      fill = const [Color(0xFF4A2A6E), Color(0xFF2A1444)];
      edge = const Color(0xFF1A0830);
    }
    final ring = switch (difficulty) {
      LevelDifficulty.superHard => const Color(0xFFD27BFF),
      LevelDifficulty.hard => const Color(0xFFFF6A4D),
      LevelDifficulty.normal => Colors.white.withValues(
        alpha: unlocked ? 0.85 : 0.2,
      ),
    };

    Widget disc = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: fill,
        ),
        border: Border.all(color: ring, width: hard ? 3.5 : 2.5),
        boxShadow: [
          BoxShadow(color: edge, offset: const Offset(0, 4)),
          if (isCurrent)
            const BoxShadow(color: Color(0x8890FF70), blurRadius: 18),
        ],
      ),
      alignment: Alignment.center,
      child: OutlinedText(
        '$level',
        fontSize: level >= 100 ? 17 : 20,
        strokeColor: edge,
        color: unlocked ? Colors.white : const Color(0x88FFFFFF),
      ),
    );
    if (isCurrent) disc = Pulsing(child: disc);

    return Semantics(
      button: unlocked,
      label:
          'Level $level'
          '${hard ? ', ${difficulty == LevelDifficulty.superHard ? 'super hard' : 'hard'}' : ''}'
          '${timed ? ', timed' : ''}'
          '${unlocked ? '' : ', locked'}',
      child: Pressable(
        onTap: unlocked ? () => onOpen(level) : null,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            disc,
            if (hard)
              Positioned(
                top: -8,
                right: -6,
                child: _HardFlame(
                  superHard: difficulty == LevelDifficulty.superHard,
                ),
              ),
            if (timed)
              const Positioned(top: -8, right: -6, child: _ClockMark()),
            if (MilestoneCrates.isCrateLevel(level) &&
                !SaveService.instance.cratesOpened.contains(level))
              const Positioned(top: -10, left: -10, child: _CrateMark()),
            if (unlocked && !isCurrent)
              Positioned(
                top: size - 6,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Padding(
                        padding: EdgeInsets.only(top: i == 1 ? 0 : 3),
                        child: Image.asset(
                          i < stars ? AssetPaths.starOn : AssetPaths.starOff,
                          width: 15,
                          height: 15,
                          cacheWidth: 48,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ClockMark extends StatelessWidget {
  const _ClockMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF2A6FDB),
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: const Icon(Icons.timer_rounded, color: Colors.white, size: 15),
    );
  }
}

class _HardFlame extends StatelessWidget {
  const _HardFlame({required this.superHard});
  final bool superHard;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: superHard ? const Color(0xFF8A2BE2) : const Color(0xFFE5483B),
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Icon(
        superHard
            ? Icons.whatshot_rounded
            : Icons.local_fire_department_rounded,
        color: Colors.white,
        size: 15,
      ),
    );
  }
}

/// A small crate on levels that hold one of Moti's crates.
class _CrateMark extends StatelessWidget {
  const _CrateMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: const Color(0xFF9A5A2A),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: const Color(0xFFFFD54A), width: 2),
        boxShadow: const [BoxShadow(blurRadius: 4, color: Color(0x88000000))],
      ),
      alignment: Alignment.center,
      child: const Text(
        '?',
        style: TextStyle(
          color: Color(0xFFFFE9A8),
          fontSize: 16,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
    );
  }
}

/// Chapter chest: closed until the chapter's last level is won.
class _Chest extends StatelessWidget {
  const _Chest({required this.open, required this.reachable});
  final bool open;
  final bool reachable;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: reachable || open ? 1 : 0.7,
      child: CustomPaint(painter: _ChestPainter(open: open)),
    );
  }
}

class _ChestPainter extends CustomPainter {
  _ChestPainter({required this.open});
  final bool open;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.1, h * 0.42, w * 0.8, h * 0.46),
      Radius.circular(w * 0.08),
    );
    canvas.drawRRect(
      body.shift(const Offset(0, 4)),
      Paint()..color = const Color(0x66000000),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFFA5612A));
    canvas.drawRect(
      Rect.fromLTWH(w * 0.1, h * 0.52, w * 0.8, h * 0.07),
      Paint()..color = const Color(0xFFFFC83D),
    );
    if (open) {
      // Coins glinting inside, lid tipped back.
      canvas.drawOval(
        Rect.fromLTWH(w * 0.16, h * 0.32, w * 0.68, h * 0.2),
        Paint()..color = const Color(0xFFFFD75E),
      );
      final lid = Path()
        ..moveTo(w * 0.12, h * 0.36)
        ..lineTo(w * 0.2, h * 0.08)
        ..lineTo(w * 0.8, h * 0.08)
        ..lineTo(w * 0.88, h * 0.36)
        ..close();
      canvas.drawPath(lid, Paint()..color = const Color(0xFF8A4E1F));
    } else {
      final lid = Path()
        ..moveTo(w * 0.1, h * 0.46)
        ..quadraticBezierTo(w * 0.5, h * 0.08, w * 0.9, h * 0.46)
        ..close();
      canvas.drawPath(lid, Paint()..color = const Color(0xFFC9823C));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.42, h * 0.48, w * 0.16, h * 0.18),
          Radius.circular(w * 0.03),
        ),
        Paint()..color = const Color(0xFFFFC83D),
      );
    }
  }

  @override
  bool shouldRepaint(_ChestPainter old) => old.open != open;
}

/// The dotted road joining the stops; the travelled part glows.
class _RoadPainter extends CustomPainter {
  _RoadPainter({
    required this.points,
    required this.doneUpTo,
    required this.glow,
  });

  final List<Offset> points;

  /// Stops already passed (road up to here is lit); -1 when locked.
  final int doneUpTo;
  final Color glow;

  Path _through(List<Offset> pts) {
    final p = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final midY = (a.dy + b.dy) / 2;
      p.cubicTo(a.dx, midY, b.dx, midY, b.dx, b.dy);
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final road = _through(points);
    canvas.drawPath(
      road,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22
        ..strokeCap = StrokeCap.round
        ..color = const Color(0x33F3D29A),
    );
    if (doneUpTo > 0) {
      final lit = _through(
        points.sublist(0, math.min(doneUpTo + 1, points.length)),
      );
      canvas.drawPath(
        lit,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 22
          ..strokeCap = StrokeCap.round
          ..color = glow.withValues(alpha: 0.45),
      );
    }
    // Dashed centre line.
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x99FFFFFF);
    for (final metric in road.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 16) {
        canvas.drawPath(metric.extractPath(d, d + 7), dash);
      }
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.doneUpTo != doneUpTo ||
      old.points.length != points.length ||
      old.glow != glow ||
      (points.isNotEmpty && old.points.first != points.first);
}
