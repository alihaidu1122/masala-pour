import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../../config/asset_paths.dart';
import '../../config/game_config.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/audio/sound_service.dart';
import '../../core/haptics/haptics_service.dart';
import '../../core/storage/progress_provider.dart';
import '../../core/crates/milestone_crates.dart';
import '../../core/storage/save_service.dart';
import '../../core/rewards/reward_rules.dart';
import '../../game/controller/saved_game.dart';
import '../../game/levels/daily_challenge.dart';
import '../../game/levels/spice_book.dart';
import '../widgets/spice_package.dart';
import '../widgets/dialogs.dart';
import '../widgets/asset_icon.dart';
import '../widgets/game_ui.dart';
import '../widgets/daily_reward_dialog.dart';
import '../crates/crate_dialog.dart';
import '../kitchen/kitchen_widgets.dart';
import '../kitchen/moti_feed_dialog.dart';
import '../widgets/coin_widgets.dart';
import '../../core/rewards/wallet_provider.dart';

/// Main menu: the spice stall (chapter progress), the daily banner, a big
/// Play button and a tab bar for the map, Spice Book, shop and settings.
class HomeScreen extends ConsumerWidget {
  /// Creates the home screen.
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final level = progress.currentLevel;

    void feedback() {
      ref.read(soundServiceProvider).playClick();
      ref.read(hapticsServiceProvider).tap();
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final quit = await showChoiceDialog(
          context,
          title: 'Quit game?',
          message: 'Your progress is saved.\nSee you soon!',
          primaryLabel: 'Keep playing',
          secondaryLabel: 'Quit',
          icon: Icons.exit_to_app_rounded,
        );
        if (quit == false) await SystemNavigator.pop();
      },
      child: Scaffold(
        body: GameBackground(
          child: Stack(
            fit: StackFit.expand,
            children: [
              const KitchenBackdrop(),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final short = box.maxHeight < 700;
                    final logoH = (box.maxHeight * (short ? 0.12 : 0.16)).clamp(
                      64.0,
                      170.0,
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Padding(
                          padding: EdgeInsets.fromLTRB(22, 8, 22, 0),
                          child: _HomeTopBar(),
                        ),
                        const Spacer(),
                        SizedBox(
                          height: logoH + (short ? 4 : 16),
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.topCenter,
                            children: [
                              EntranceFade(
                                offsetY: -30,
                                child: Bobbing(
                                  child: Image.asset(
                                    AssetPaths.appLogo,
                                    height: logoH,
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.high,
                                    errorBuilder: (_, _, _) => OutlinedText(
                                      GameConfig.appName,
                                      fontSize: 44,
                                      color: GameConfig.brandAccent,
                                    ),
                                  ),
                                ),
                              ),
                              // Moti sits under the logo's corner; tap him.
                              Positioned(
                                right: 18,
                                bottom: -6,
                                child: EntranceFade(
                                  delay: const Duration(milliseconds: 400),
                                  child: MotiGreeter(width: logoH * 0.62),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: EntranceFade(
                            delay: const Duration(milliseconds: 120),
                            child: _SpiceStall(
                              level: level,
                              compact: short,
                              onTap: () {
                                feedback();
                                Navigator.of(context)
                                    .pushNamed(AppRoutes.levelSelect);
                              },
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            22,
                            short ? 6 : 14,
                            22,
                            0,
                          ),
                          child: EntranceFade(
                            delay: const Duration(milliseconds: 160),
                            child: KitchenHomeCard(compact: short),
                          ),
                        ),
                        SizedBox(height: short ? 10 : 14),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: EntranceFade(
                            delay: const Duration(milliseconds: 200),
                            child: _DailyBanner(
                              onTap: () {
                                feedback();
                                Navigator.of(context)
                                    .pushNamed(AppRoutes.daily);
                              },
                            ),
                          ),
                        ),
                        SizedBox(height: short ? 10 : 20),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: EntranceFade(
                            delay: const Duration(milliseconds: 260),
                            // An unfinished attempt shows on the Play button.
                            child: ValueListenableBuilder<int>(
                              valueListenable: SaveService.savedGameRevision,
                              builder: (context, _, _) => Pulsing(
                                child: CandyButton(
                                  label: 'Play',
                                  subtitle: _hasSavedAttempt(level)
                                      ? 'Continue level $level'
                                      : 'Level $level',
                                  height: short ? 66 : 84,
                                  fontSize: short ? 30 : 34,
                                  icon: const AssetIcon(
                                    AssetPaths.play,
                                    size: 42,
                                  ),
                                  onPressed: () {
                                    feedback();
                                    Navigator.of(context).pushNamed(
                                      AppRoutes.game,
                                      arguments: level,
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        EntranceFade(
                          delay: const Duration(milliseconds: 340),
                          child: _HomeTabBar(onTap: feedback),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The player's market stall: the current chapter, its progress to the
/// chest, and a shelf that fills with every spice found so far.
class _SpiceStall extends StatelessWidget {
  const _SpiceStall({
    required this.level,
    required this.onTap,
    this.compact = false,
  });

  final int level;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final per = GameConfig.levelsPerChapter;
    final chapter = (level - 1) ~/ per;
    final theme = GameConfig.chapterFor(level);
    final first = chapter * per + 1;
    var done = 0;
    for (var id = first; id < first + per; id++) {
      if (SaveService.instance.starsForLevel(id) > 0) done++;
    }
    final next = SpiceBook.nextAfter(level);
    final jar = compact ? 26.0 : 30.0;

    return Semantics(
      button: true,
      label:
          'Chapter ${chapter + 1}, ${theme.name}. $done of $per levels done. '
          'Open the Spice Route map.',
      child: Pressable(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF6B3A1C), Color(0xFF3B1D0D)],
            ),
            border: Border.all(color: const Color(0xFFE8A93A), width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x77000000),
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                child: SizedBox(
                  height: compact ? 18 : 22,
                  child: CustomPaint(
                    painter: _AwningPainter(theme.glow, theme.top),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(14, compact ? 8 : 10, 14, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CHAPTER ${chapter + 1}',
                            style: const TextStyle(
                              color: Color(0xFFFFD98A),
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.4,
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: OutlinedText(theme.name, fontSize: 20),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.map_rounded,
                      color: Color(0xFFFFD98A),
                      size: 22,
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'Map',
                      style: TextStyle(
                        color: Color(0xFFFFD98A),
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              // The shelf: found spices in colour, the rest as shadows.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final e in SpiceBook.entries)
                      SpiceBook.isFound(e, level)
                          ? SpicePackageIcon(colorId: e.colorId, size: jar)
                          : Opacity(
                              opacity: 0.25,
                              child: ColorFiltered(
                                colorFilter: const ColorFilter.mode(
                                  Color(0xFF120818),
                                  BlendMode.srcATop,
                                ),
                                child: SpicePackageIcon(
                                  colorId: e.colorId,
                                  size: jar,
                                ),
                              ),
                            ),
                  ],
                ),
              ),
              Container(
                height: 5,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFB27238),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(14, 8, 14, compact ? 10 : 12),
                child: Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: done / per,
                          minHeight: 9,
                          backgroundColor: const Color(0x55000000),
                          valueColor: const AlwaysStoppedAnimation(
                            Color(0xFFFFC83D),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$done/$per',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.inventory_2_rounded,
                      color: Color(0xFFFFC83D),
                      size: 18,
                    ),
                  ],
                ),
              ),
              if (!compact) const _CrateLine(),
              if (next != null && !compact && !_CrateLine.visible)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'New spice at level ${next.unlockLevel}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xCCFFE6C2),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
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

/// "Moti's crate at level N": the next fixed reward, or a waiting crate.
/// Tapping opens the jar collection.
class _CrateLine extends StatefulWidget {
  const _CrateLine();

  /// Whether there is a crate to show (it then replaces the spice line).
  static bool get visible =>
      CrateDialog.pending().isNotEmpty ||
      MilestoneCrates.next(SaveService.instance.levelsCompleted) != null;

  @override
  State<_CrateLine> createState() => _CrateLineState();
}

class _CrateLineState extends State<_CrateLine> {
  @override
  Widget build(BuildContext context) {
    final save = SaveService.instance;
    final waiting = CrateDialog.pending().length;
    final next = MilestoneCrates.next(save.levelsCompleted);
    if (waiting == 0 && next == null) return const SizedBox.shrink();
    final text = waiting > 0
        ? (waiting == 1
              ? 'A crate is waiting! Tap to open'
              : '$waiting crates are waiting!')
        : "Moti's mystery crate at level $next";
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      child: Pressable(
        onTap: () async {
          if (waiting > 0) {
            await CrateDialog.showPending(context);
          } else {
            await Navigator.of(context).pushNamed(AppRoutes.jars);
          }
          if (mounted) setState(() {});
        },
        child: Container(
          height: 22,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: waiting > 0
                ? const Color(0xFFFF9A2E)
                : const Color(0x33FFC83D),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0x88FFC83D)),
          ),
          child: Row(
            children: [
              const Text('🎁', style: TextStyle(fontSize: 12, height: 1)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white70,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Striped stall awning in the chapter's colours, with a scalloped edge.
class _AwningPainter extends CustomPainter {
  const _AwningPainter(this.a, this.b);
  final Color a;
  final Color b;

  @override
  void paint(Canvas canvas, Size size) {
    const stripes = 10;
    final w = size.width / stripes;
    final h = size.height;
    for (var i = 0; i < stripes; i++) {
      final path = Path()
        ..moveTo(i * w, 0)
        ..lineTo(i * w + w, 0)
        ..lineTo(i * w + w, h * 0.6)
        ..quadraticBezierTo(i * w + w / 2, h * 1.15, i * w, h * 0.6)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = i.isEven ? a : const Color(0xFFFFF1DA),
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 3),
      Paint()..color = b.withValues(alpha: 0.6),
    );
  }

  @override
  bool shouldRepaint(_AwningPainter old) => old.a != a || old.b != b;
}

/// Today's Daily Challenge: streak flame and today's coins, or "done".
class _DailyBanner extends StatelessWidget {
  const _DailyBanner({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final done = SaveService.instance.completedDailyDates;
    final finished = done.contains(DailyChallenge.dateKey(now));
    final streak = DailyChallenge.streak(done, now);
    final coins = RewardRules.dailyCoinsForStreak(
      DailyChallenge.streakDayForToday(done, now),
    );
    final title = finished ? 'Daily done!' : 'Daily Challenge';
    final sub = finished
        ? 'Come back tomorrow to keep your streak'
        : streak > 0
        ? 'Keep your $streak-day streak going'
        : 'A new puzzle every day';

    return Semantics(
      button: true,
      label: '$title. $sub.',
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              colors: finished
                  ? const [Color(0xFF3C2A5C), Color(0xFF2B1C45)]
                  : const [Color(0xFFFF9A2E), Color(0xFFE8551F)],
            ),
            border: Border.all(
              color: finished
                  ? const Color(0x55FFFFFF)
                  : const Color(0xFFFFD38A),
              width: 2,
            ),
          ),
          child: Row(
            children: [
              _StreakFlame(count: streak, lit: !finished || streak > 0),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OutlinedText(title, fontSize: 18),
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (finished)
                const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF7DDB5B),
                  size: 30,
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x55000000),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CoinIcon(size: 18),
                      const SizedBox(width: 4),
                      Text(
                        '+$coins',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Flame with the streak count on it.
class _StreakFlame extends StatelessWidget {
  const _StreakFlame({required this.count, required this.lit});
  final int count;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.local_fire_department_rounded,
            size: 44,
            color: lit ? const Color(0xFFFFE066) : const Color(0x66FFFFFF),
          ),
          if (count > 0)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                '$count',
                style: const TextStyle(
                  color: Color(0xFF8A2A00),
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Wooden tab bar: Map, Spice Book, Shop and Settings.
class _HomeTabBar extends StatelessWidget {
  const _HomeTabBar({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nav = Navigator.of(context);
    void go(String route) {
      onTap();
      nav.pushNamed(route);
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xEE603418), Color(0xEE3A1C0C)],
        ),
        border: Border.all(color: const Color(0xFFE8A93A), width: 2),
      ),
      child: Row(
        children: [
          _Tab(
            label: 'Map',
            icon: const Icon(
              Icons.map_rounded,
              color: Color(0xFFFFD98A),
              size: 30,
            ),
            onTap: () => go(AppRoutes.levelSelect),
          ),
          _Tab(
            label: 'Spice Book',
            icon: const Icon(
              Icons.menu_book_rounded,
              color: Color(0xFFFF9EC4),
              size: 30,
            ),
            onTap: () => go(AppRoutes.spiceBook),
          ),
          _Tab(
            label: 'Shop',
            icon: const AssetIcon(AssetPaths.shop, size: 32),
            onTap: () => go(AppRoutes.shop),
          ),
          _Tab(
            label: 'Settings',
            icon: const AssetIcon(AssetPaths.settings, size: 32),
            onTap: () => go(AppRoutes.settings),
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.icon, required this.onTap});
  final String label;
  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 34, child: Center(child: icon)),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Whether campaign [level] has an unfinished, saved attempt.
bool _hasSavedAttempt(int level) {
  final json = SaveService.instance.loadSavedGameJson();
  final saved = json == null ? null : SavedGame.fromJson(json);
  return saved?.key == SavedGame.campaignKey(level);
}

/// Gift (daily reward) button and coin balance. Opens the daily reward
/// automatically once per app session when it is waiting.
class _HomeTopBar extends ConsumerStatefulWidget {
  const _HomeTopBar();

  static bool _autoShown = false;

  @override
  ConsumerState<_HomeTopBar> createState() => _HomeTopBarState();
}

class _HomeTopBarState extends ConsumerState<_HomeTopBar> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _HomeTopBar._autoShown || isUnderTest) return;
      // Brand-new players go straight to level 1: no popups before their
      // first win.
      if (SaveService.instance.levelsCompleted == 0) return;
      if (GameConfig.promoLevel != null) return; // promo recordings
      if (ref.read(walletProvider).canClaimLogin) {
        _HomeTopBar._autoShown = true;
        Future<void>.delayed(const Duration(milliseconds: 700), () async {
          if (!mounted) return;
          await showDailyRewardDialog(context);
          if (mounted) await CrateDialog.showPending(context);
          // Then Moti asks for his daily treat (once a day).
          if (mounted) await MotiFeedDialog.maybeAsk(context);
        });
      } else if (CrateDialog.pending().isNotEmpty ||
          (!SaveService.instance.motiFedToday() &&
              !SaveService.instance.motiAskedToday())) {
        _HomeTopBar._autoShown = true;
        Future<void>.delayed(const Duration(milliseconds: 900), () async {
          if (!mounted) return;
          await CrateDialog.showPending(context);
          if (mounted) await MotiFeedDialog.maybeAsk(context);
        });
      } else {
        // After the first few levels, ask once to allow notifications.
        Future<void>.delayed(const Duration(milliseconds: 900), () {
          if (mounted) {
            unawaited(NotificationService.instance.maybeAskPermission());
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(walletProvider);
    return Row(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            RoundIconButton(
              size: 48,
              tooltip: 'Daily reward',
              onPressed: () => showDailyRewardDialog(context),
              child: const Icon(
                Icons.card_giftcard_rounded,
                color: Color(0xFFFFC93C),
                size: 28,
              ),
            ),
            if (wallet.canClaimLogin)
              Positioned(
                right: 2,
                top: 2,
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
        ),
        const Spacer(),
        CoinPill(
          amount: wallet.coins,
          onTap: () => Navigator.of(context).pushNamed(AppRoutes.shop),
        ),
      ],
    );
  }
}
