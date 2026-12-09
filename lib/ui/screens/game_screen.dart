import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../../config/game_config.dart';
import '../../core/rewards/wallet_provider.dart';
import '../../core/rewards/reward_rules.dart';
import '../../config/asset_paths.dart';
import '../../core/ads/ad_service.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/audio/ambience_service.dart';
import '../../core/audio/sound_service.dart';
import '../../core/haptics/haptics_service.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/settings/settings_model.dart';
import '../../core/storage/progress_provider.dart';
import '../../core/storage/save_service.dart';
import '../../game/controller/game_controller.dart';
import '../../game/controller/saved_game.dart';
import '../../game/flame/sort_game.dart';
import '../../game/levels/adaptive_difficulty.dart';
import '../../game/levels/daily_challenge.dart';
import '../../game/levels/spice_book.dart';
import '../../game/levels/level.dart';
import '../../game/logic/jar.dart';
import '../widgets/dialogs.dart';
import '../widgets/spice_package.dart';
import '../widgets/hud.dart';
import '../widgets/level_banners.dart';
import '../widgets/tutorial_overlay.dart';
import 'daily_screen.dart';

/// Full-screen game view: Flame board + Flutter HUD overlay.
class GameScreen extends ConsumerStatefulWidget {
  /// Creates the game screen for [level] (campaign) or [dailyLevel].
  const GameScreen({super.key, this.level = 1, this.dailyKey, this.dailyLevel});

  final int level;
  final String? dailyKey;
  final Level? dailyLevel;

  bool get isDaily => dailyLevel != null;

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  late final SortGame _game;
  bool _winShown = false;
  bool _stuckShown = false;
  bool _showTutorial = false;
  bool _introDismissed = false;

  /// One free helper per level when no ad video is available.
  bool _freeHelperUsed = false;
  DateTime? _startedAt;

  /// The level as shipped (tuning is applied on top for each try).
  Level? _base;

  /// How this try went, for the skill rating.
  int _attemptUndos = 0;
  bool _attemptStuck = false;
  int _attemptHelpers = 0;
  bool _outOfPoursShown = false;

  SkillProfile get _profile =>
      SkillProfile.fromJson(SaveService.instance.loadSkillHistoryJson());

  /// Rules for this try: adapted to the player on campaign levels.
  LevelTuning _tuningFor(Level base, {int? attempts}) {
    if (widget.isDaily) return LevelTuning.plain(base);
    return AdaptiveDifficulty.tune(
      base,
      tier: _profile.tier,
      attempts: attempts ?? SaveService.instance.restartCount(widget.level),
    );
  }

  /// The resume save waits until the pour animation is over: encoding the
  /// move history and writing it at the start of a pour made it hitch on
  /// slow phones. It is flushed right away when leaving or backgrounding.
  Timer? _saveTimer;
  Future<void> Function()? _pendingSave;
  late final AppLifecycleListener _lifecycle;

  /// Calm background sound is paused while this is true (app hidden).
  bool _ambienceHeld = false;

  void _holdAmbience(bool hold) {
    if (hold == _ambienceHeld) return;
    _ambienceHeld = hold;
    hold ? AmbienceService.instance.hold() : AmbienceService.instance.release();
  }

  CalmMood get _mood => widget.isDaily
      ? GameConfig.chapters.first.mood
      : GameConfig.chapterFor(widget.level).mood;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _flushSave();
        _holdAmbience(true);
      },
      onShow: () => _holdAmbience(false),
      onPause: _flushSave,
      onDetach: _flushSave,
    );

    if (!widget.isDaily && widget.level == 1) {
      _showTutorial = true;
    }

    final settings = ref.read(settingsControllerProvider);
    _game = SortGame(
      controller: ref.read(gameControllerProvider.notifier),
      onLevelComplete: _onWin,
      onStuck: _onStuck,
      soundService: ref.read(soundServiceProvider),
      hapticsService: ref.read(hapticsServiceProvider),
      colorBlindMode: settings.colorBlindMode,
      speedFactor: settings.fastAnimations ? 2.0 : 1.0,
    );
    AmbienceService.instance
      ..setEnabled(settings.musicOn)
      ..onSkyFlash = _game.skyFlash;
    _game.calmScene.autoFlash = !settings.musicOn;
    unawaited(AmbienceService.instance.play(_mood, owner: this));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_loadOrResume());
      _startedAt = DateTime.now();
      ref
          .read(analyticsServiceProvider)
          .levelStart(widget.level, isDaily: widget.isDaily);
    });
  }

  // ── Save & resume ─────────────────────────────────────────────────────────

  /// Slot key for this level, or null when it can't be saved.
  String? get _saveKey {
    if (!widget.isDaily) return SavedGame.campaignKey(widget.level);
    final key = widget.dailyKey;
    return key == null ? null : SavedGame.dailyKey(key);
  }

  SavedGame? _readSaved() {
    final key = _saveKey;
    final json = SaveService.instance.loadSavedGameJson(daily: widget.isDaily);
    final saved = json == null ? null : SavedGame.fromJson(json);
    return saved != null && saved.key == key ? saved : null;
  }

  /// Loads the level, continuing an unfinished attempt when there is one and
  /// asking the player whether to keep it or start over.
  Future<void> _loadOrResume() async {
    final ctrl = ref.read(gameControllerProvider.notifier);
    final saved = _readSaved();
    try {
      final level = widget.dailyLevel ?? await ctrl.fetchLevel(widget.level);
      if (!mounted) return;
      _base = level;
      final tuning = _tuningFor(level);
      if (saved == null) {
        ctrl.loadLevelData(level, tuning: tuning);
        _announceTuning(tuning);
        _announceNewSpice();
        return;
      }
      ctrl.resumeLevel(level, saved, tuning: tuning);
      final resumed = ref.read(gameControllerProvider);
      if (resumed.moveCount == 0) return; // Saved game didn't fit the level.
      setState(() {
        _showTutorial = false;
        _introDismissed = true;
      });
      // Let the board appear before asking.
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      final keep = await showChoiceDialog(
        context,
        title: 'Welcome back!',
        message:
            'You have ${resumed.moveCount} '
            '${resumed.moveCount == 1 ? 'move' : 'moves'} on this level.\n'
            'Pick up where you left off?',
        primaryLabel: 'Continue',
        secondaryLabel: 'Start over',
        icon: Icons.play_circle_fill_rounded,
      );
      if (mounted && keep == false) _resetLevel();
    } catch (_) {
      // Never leave the player on an endless spinner.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load this level.')),
      );
      Navigator.of(context).maybePop();
    }
  }

  /// Tells the player when a try got a helping hand.
  /// "New spice!" when this campaign level is the first to use a spice.
  void _announceNewSpice() {
    if (widget.isDaily || widget.level <= 1 || !mounted) return;
    final spice = SpiceBook.newAt(widget.level);
    if (spice == null) return;
    final color = GameConfig.spiceById(spice.colorId).color;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        // Float above the booster tray so the buttons stay usable.
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 130),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: const Color(0xFF2B1640),
        content: Row(
          children: [
            SpicePackageIcon(colorId: spice.colorId, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'New spice: '),
                    TextSpan(
                      text: spice.name,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const TextSpan(text: '! Added to your Spice Book.'),
                  ],
                ),
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _announceTuning(LevelTuning tuning) {
    if (!tuning.spareJar || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Tricky one! A spare jar was added for this try.'),
      ),
    );
  }

  /// Saves (or clears) the unfinished attempt after every change, so leaving
  /// the screen or the app being killed never loses progress.
  void _persist(GameState next) {
    final key = _saveKey;
    if (key == null || next.board == null) return;
    final ourLevel = widget.isDaily
        ? next.level == widget.dailyLevel
        : next.level?.id == widget.level;
    if (!ourLevel) return;
    final save = SaveService.instance;
    final daily = widget.isDaily;
    if (next.phase == GamePhase.won) {
      _cancelSave();
      unawaited(save.clearSavedGame(daily: daily));
      return;
    }
    if (next.phase != GamePhase.playing &&
        next.phase != GamePhase.stuck &&
        next.phase != GamePhase.outOfPours) {
      return;
    }
    final snap = ref.read(gameControllerProvider.notifier).snapshotFor(key);
    _pendingSave = snap == null
        ? () => save.clearSavedGame(daily: daily)
        : () => save.saveGameJson(snap.toJson(), daily: daily);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 900), _flushSave);
  }

  void _flushSave() {
    _saveTimer?.cancel();
    _saveTimer = null;
    final pending = _pendingSave;
    _pendingSave = null;
    if (pending != null) unawaited(pending());
  }

  void _cancelSave() {
    _saveTimer?.cancel();
    _saveTimer = null;
    _pendingSave = null;
  }

  @override
  void dispose() {
    _flushSave();
    _holdAmbience(false);
    unawaited(AmbienceService.instance.stop(owner: this));
    _lifecycle.dispose();
    super.dispose();
  }

  /// Back button, back swipe and the Home button all come here.
  Future<void> _confirmLeave() async {
    final s = ref.read(gameControllerProvider);
    final inProgress =
        s.moveCount > 0 &&
        (s.phase == GamePhase.playing || s.phase == GamePhase.stuck);
    if (inProgress) {
      final leave = await showChoiceDialog(
        context,
        title: 'Leave level?',
        message:
            'Your progress is saved.\n'
            'You can continue this level later.',
        primaryLabel: 'Keep playing',
        secondaryLabel: 'Leave',
        icon: Icons.pause_circle_filled_rounded,
      );
      if (leave != false || !mounted) return;
    }
    _flushSave();
    Navigator.of(context)
        .popUntil((r) => r.settings.name == AppRoutes.home || r.isFirst);
  }

  Future<bool> _watchRewarded(String placement) async {
    final ads = ref.read(adServiceProvider);
    final analytics = ref.read(analyticsServiceProvider);
    if (ads.isShowingRewarded) return false;
    analytics.rewardedOffer(placement);
    AmbienceService.instance.hold();
    final bool ok;
    try {
      ok = await ads.showRewarded(placement);
    } finally {
      AmbienceService.instance.release();
    }
    if (ok) {
      analytics.rewardedWatched(placement);
      if (placement == RewardedPlacement.extraJar ||
          placement == RewardedPlacement.skip ||
          placement == RewardedPlacement.extraPours) {
        _attemptHelpers++;
      }
      switch (placement) {
        case RewardedPlacement.undo:
          analytics.undoUsed(source: 'ad');
        case RewardedPlacement.extraJar:
          analytics.extraJarUsed(source: 'ad');
        case RewardedPlacement.skip:
          analytics.skipUsed(source: 'ad');
      }
    } else {
      analytics.rewardedFailed(placement, reason: 'not_completed');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ad not available, try again later')),
        );
      }
    }
    return ok;
  }

  /// Offers a helper for a rewarded ad or [price] coins. Returns true when
  /// the player earned it.
  Future<bool> _getHelper({
    required String placement,
    required String title,
    required String description,
    required String asset,
    required int price,
  }) async {
    final choice = await GameDialogs.showHelperOffer(
      context,
      title: title,
      description: description,
      asset: asset,
      price: price,
      coins: ref.read(walletProvider).coins,
    );
    if (!mounted || choice == null) return false;
    if (choice == HelperChoice.coins) {
      final ok = await ref
          .read(walletProvider.notifier)
          .trySpend(price, sink: placement);
      if (ok) {
        if (placement != RewardedPlacement.undo) _attemptHelpers++;
        ref.read(soundServiceProvider).playComplete();
        final analytics = ref.read(analyticsServiceProvider);
        switch (placement) {
          case RewardedPlacement.undo:
            analytics.undoUsed(source: 'coins');
          case RewardedPlacement.extraJar:
            analytics.extraJarUsed(source: 'coins');
          case RewardedPlacement.skip:
            analytics.skipUsed(source: 'coins');
        }
      }
      return ok;
    }
    final ads = ref.read(adServiceProvider);
    if (ads.isShowingRewarded) return false;
    if (!ads.isRewardedReady(placement)) {
      // No video to show: never leave the player stuck. The first time per
      // level the helper is free; after that we suggest coins.
      unawaited(ads.preloadRewarded(placement));
      final messenger = ScaffoldMessenger.of(context);
      if (!_freeHelperUsed) {
        _freeHelperUsed = true;
        if (placement != RewardedPlacement.undo) _attemptHelpers++;
        messenger.showSnackBar(
          const SnackBar(
            content: Text('No video available right now, this one is free!'),
          ),
        );
        return true;
      }
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No video right now. Try again soon or use coins.'),
        ),
      );
      return false;
    }
    return _watchRewarded(placement);
  }

  void _onWin() {
    if (_winShown || !mounted) return;
    _winShown = true;
    AmbienceService.instance.soften();

    final state = ref.read(gameControllerProvider);
    final seconds = _startedAt == null
        ? 0
        : DateTime.now().difference(_startedAt!).inSeconds;

    ref
        .read(analyticsServiceProvider)
        .levelComplete(
          level: widget.level,
          moves: state.moveCount,
          stars: state.stars ?? 1,
          seconds: seconds,
          isDaily: widget.isDaily,
        );

    if (!widget.isDaily) _recordSkill(state);

    // Coins: full reward on the first clear, a little on replays; a chest
    // for finishing a chapter; a bonus for today's Daily Challenge.
    final wallet = ref.read(walletProvider.notifier);
    final save = SaveService.instance;
    var coins = 0;
    var chestCoins = 0;
    String? chestLabel;
    var routeStep = 0;
    var routeChest = false;
    if (widget.isDaily) {
      final key = widget.dailyKey;
      if (key != null && !save.dailyCoinsPaid(key)) {
        coins = RewardRules.dailyCoinsForStreak(
          DailyChallenge.streakDayForToday(
            save.completedDailyDates,
            DateTime.now(),
          ),
        );
        wallet.claimDailyChallenge(key, amount: coins);
      }
    } else {
      final firstClear = save.starsForLevel(widget.level) == 0;
      final tier = (state.level?.difficulty ?? LevelDifficulty.normal).index;
      coins = firstClear
          ? RewardRules.levelCoins(
              stars: state.stars ?? 1,
              difficultyTier: tier,
            )
          : RewardRules.replayCoins;
      wallet.add(coins, source: firstClear ? 'level_win' : 'level_replay');
      routeStep = RewardRules.routeChestStep(widget.level);
      if (firstClear && routeStep == RewardRules.routeChestEvery) {
        routeChest = true;
        chestCoins += RewardRules.routeChestCoins;
        chestLabel = 'Route chest!';
        wallet.add(RewardRules.routeChestCoins, source: 'route_chest');
      }
      final chapter = GameConfig.chapterIndex(widget.level);
      if (widget.level % GameConfig.levelsPerChapter == 0 &&
          !save.chestsClaimed.contains(chapter)) {
        chestCoins += RewardRules.chapterChestCoins(chapter);
        chestLabel = '${GameConfig.chapterFor(widget.level).name} chest!';
        wallet.claimChest(chapter);
      }
    }

    var orderCoins = 0;
    if (state.orderStatus == OrderStatus.fulfilled) {
      orderCoins = RewardRules.customerOrderCoins;
      wallet.add(orderCoins, source: 'customer_order');
    }
    final closeCall = (state.poursLeft ?? 99) <= 3;

    if (widget.isDaily) {
      recordDailyWinIfNeeded(ref, widget.dailyKey);
    } else {
      ref
          .read(progressProvider.notifier)
          .onLevelComplete(
            levelId: widget.level,
            stars: state.stars ?? 1,
            moves: state.moveCount,
          );
      ref.read(adServiceProvider).onLevelCompleted();
    }

    GameDialogs.showWin(
      context,
      level: widget.isDaily ? 0 : widget.level,
      stars: state.stars ?? 1,
      moves: state.moveCount,
      par: state.par,
      coins: coins,
      chestCoins: chestCoins,
      chestLabel: chestLabel,
      routeStep: routeStep,
      routeChest: routeChest,
      orderCoins: orderCoins,
      closeCall: closeCall,
      onDoubleCoins: coins <= 0
          ? null
          : () async {
              final ok = await _watchRewarded(RewardedPlacement.doubleCoins);
              if (ok && mounted) {
                ref
                    .read(walletProvider.notifier)
                    .add(coins, source: 'double_coins');
              }
              return ok;
            },
      onNext: () async {
        Navigator.of(context).pop();
        if (widget.isDaily) {
          Navigator.of(context).pop();
          return;
        }
        AmbienceService.instance.hold();
        final bool shown;
        try {
          shown = await ref
              .read(adServiceProvider)
              .maybeShowInterstitialAfterWin(completedLevelId: widget.level);
        } finally {
          AmbienceService.instance.release();
        }
        if (shown) {
          ref.read(analyticsServiceProvider).interstitialShown();
        }
        _goToLevel(widget.level + 1);
      },
      onReplay: () {
        Navigator.of(context).pop();
        _resetLevel();
      },
    );
  }

  /// Adds this level's result to the skill history (campaign only).
  void _recordSkill(GameState state) {
    final base = _base;
    if (base == null) return;
    final result = LevelResult(
      level: widget.level,
      par: base.par,
      moves: state.moveCount,
      undos: _attemptUndos,
      restarts: SaveService.instance.restartCount(widget.level),
      stuck: _attemptStuck,
      helpers: _attemptHelpers,
    );
    final next = _profile.record(result);
    unawaited(SaveService.instance.saveSkillHistoryJson(next.toJson()));
    ref
        .read(analyticsServiceProvider)
        .skillUpdate(tier: next.tier.name, rating: next.rating);
  }

  /// The pour limit ran out: offer more pours or a fresh try.
  void _onOutOfPours() {
    if (_outOfPoursShown || !mounted) return;
    _outOfPoursShown = true;
    _attemptStuck = true;
    ref.read(analyticsServiceProvider).levelStuck(widget.level);
    GameDialogs.showOutOfPours(
      context,
      extra: AdaptiveDifficulty.extraPours,
      price: RewardRules.extraPoursPrice,
      onMore: () async {
        Navigator.of(context).pop();
        final ok = await _getHelper(
          placement: RewardedPlacement.extraPours,
          title: '+${AdaptiveDifficulty.extraPours} Pours',
          description: 'Keep going on this level.',
          asset: AssetPaths.skip,
          price: RewardRules.extraPoursPrice,
        );
        _outOfPoursShown = false;
        if (ok && mounted) {
          ref
              .read(gameControllerProvider.notifier)
              .grantPours(AdaptiveDifficulty.extraPours);
        } else if (mounted) {
          _onOutOfPours();
        }
      },
      onRestart: () {
        Navigator.of(context).pop();
        _resetLevel();
      },
    );
  }

  void _onStuck() {
    if (_stuckShown || !mounted) return;
    _stuckShown = true;
    _attemptStuck = true;
    ref.read(analyticsServiceProvider).levelStuck(widget.level);

    final s = ref.read(gameControllerProvider);
    final canSkip =
        !widget.isDaily &&
        ref.read(progressProvider.notifier).canSkip(widget.level);

    GameDialogs.showStuck(
      context,
      canUndo: s.undosLeft > 0,
      canAddJar: !s.extraJarAdded,
      canSkip: canSkip,
      onUndo: () {
        Navigator.of(context).pop();
        _doUndo();
      },
      onRestart: () {
        Navigator.of(context).pop();
        _resetLevel();
      },
      onAddJar: () async {
        Navigator.of(context).pop();
        _stuckShown = false;
        await _requestExtraJar();
      },
      onSkip: () async {
        Navigator.of(context).pop();
        final ok = await _getHelper(
          placement: RewardedPlacement.skip,
          title: 'Skip Level',
          description: 'Move straight on to the next level.',
          asset: AssetPaths.skip,
          price: RewardRules.skipPrice,
        );
        if (ok && mounted) {
          _cancelSave();
          unawaited(SaveService.instance.clearSavedGame());
          ref
              .read(progressProvider.notifier)
              .onLevelComplete(levelId: widget.level, stars: 1, moves: 0);
          _goToLevel(widget.level + 1);
        } else {
          _stuckShown = false;
        }
      },
    );
  }

  void _resetLevel() {
    ref.read(soundServiceProvider).playTap();
    ref.read(hapticsServiceProvider).tap();
    _winShown = false;
    _stuckShown = false;
    _outOfPoursShown = false;
    unawaited(AmbienceService.instance.play(_mood, owner: this));
    final ctrl = ref.read(gameControllerProvider.notifier);
    final base = _base;
    if (widget.isDaily || base == null) {
      ctrl.restart();
    } else {
      // Each new try is tuned again: a few more pours, maybe a spare jar.
      final attempts = SaveService.instance.restartCount(widget.level) + 1;
      final tuning = _tuningFor(base, attempts: attempts);
      ctrl.retune(tuning);
      _announceTuning(tuning);
      ref.read(progressProvider.notifier).onRestart(widget.level);
      ref.read(analyticsServiceProvider).levelRestart(widget.level);
    }
    _startedAt = DateTime.now();
  }

  void _goToLevel(int id) {
    if (id > GameConfig.totalLevels) {
      // Campaign finished: back to the menu instead of a missing level.
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context)
          .popUntil((r) => r.settings.name == AppRoutes.home || r.isFirst);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'You finished every level! New levels are on the way — '
            'try the Daily Challenge meanwhile.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pushReplacementNamed(AppRoutes.game, arguments: id);
  }

  Future<void> _doUndo() async {
    final s = ref.read(gameControllerProvider);
    _stuckShown = false;
    // Nothing to take back: don't spend an undo, log it, or offer an ad.
    if (!ref.read(gameControllerProvider.notifier).hasUndoHistory) return;

    if (s.undosLeft <= 0) {
      final ok = await _getHelper(
        placement: RewardedPlacement.undo,
        title: 'Out of Undos',
        description: 'Get 3 more undos for this level.',
        asset: AssetPaths.undo,
        price: RewardRules.undoPackPrice,
      );
      if (ok && mounted) {
        ref.read(gameControllerProvider.notifier).grantUndos(3);
        await _doUndo();
      }
      return;
    }

    ref.read(soundServiceProvider).playTap();
    ref.read(hapticsServiceProvider).tap();
    SaveService.instance.recordUndoUsed();
    _attemptUndos++;
    ref.read(analyticsServiceProvider).undoUsed();
    ref.read(gameControllerProvider.notifier).undo();
  }

  void _openSettings() {
    ref.read(soundServiceProvider).playTap();
    ref.read(hapticsServiceProvider).tap();
    Navigator.of(context).pushNamed(AppRoutes.settings);
  }

  Future<void> _requestExtraJar() async {
    ref.read(soundServiceProvider).playTap();
    final ok = await _getHelper(
      placement: RewardedPlacement.extraJar,
      title: '+1 Jar',
      description: 'Add an empty jar to this level.',
      asset: AssetPaths.addJar,
      price: RewardRules.extraJarPrice,
    );
    if (ok && mounted) {
      ref.read(gameControllerProvider.notifier).addExtraJar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameControllerProvider);
    // Board area between the HUD bars (set before the board is synced).
    final pad = MediaQuery.paddingOf(context);
    final spike =
        (state.level?.difficulty ?? LevelDifficulty.normal) !=
        LevelDifficulty.normal;
    final usableH = MediaQuery.sizeOf(context).height - pad.vertical;
    final compactHud = GameHud.useCompact(usableH);
    _game.topInset =
        pad.top + GameHud.topExtent(compact: compactHud, spike: spike);
    _game.bottomInset = pad.bottom + GameHud.bottomExtent(compact: compactHud);
    _game.theme = widget.isDaily
        ? GameConfig.chapters.first
        : GameConfig.chapterFor(widget.level);

    ref.listen<GameState>(gameControllerProvider, (prev, next) {
      if (next.board != null) _game.syncBoard(next.board!);
      if (next.phase == GamePhase.outOfPours &&
          prev?.phase != GamePhase.outOfPours) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _onOutOfPours());
      }
      if (prev?.board != next.board ||
          prev?.phase != next.phase ||
          prev?.moveCount != next.moveCount ||
          prev?.undosLeft != next.undosLeft ||
          prev?.pourLimit != next.pourLimit) {
        _persist(next);
      }
    });
    if (state.board != null) {
      _game.syncBoard(state.board!);
    }

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _game.calmScene.enabled = !reduceMotion;
    _game.aurora.animate = !reduceMotion;

    ref.listen<SettingsModel>(settingsControllerProvider, (_, next) {
      AmbienceService.instance.setEnabled(next.musicOn);
      _game.calmScene.autoFlash = !next.musicOn;
      _game.applySettings(
        colorBlind: next.colorBlindMode,
        speed: next.fastAnimations ? 2.0 : 1.0,
        sound: ref.read(soundServiceProvider),
        haptics: ref.read(hapticsServiceProvider),
      );
    });

    final displayLevel = widget.isDaily ? 'Daily' : '${widget.level}';
    final packageColors =
        (state.level?.jars.expand((jar) => jar).toSet().toList() ?? <int>[])
          ..sort();
    final packedColors = <int>{
      for (final jar in state.board?.jars ?? const <Jar>[])
        if (jar.isComplete) jar.layers.first,
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmLeave());
      },
      child: Scaffold(
        backgroundColor: GameConfig.gameBackground,
        body: Stack(
          children: [
            GameWidget(game: _game),
            SafeArea(
              child: GameHud(
                levelLabel: displayLevel,
                moveCount: state.moveCount,
                undosLeft: state.undosLeft,
                par: state.par,
                canUndo:
                    (state.phase == GamePhase.playing ||
                        state.phase == GamePhase.stuck) &&
                    ref.read(gameControllerProvider.notifier).hasUndoHistory,
                canAddJar: !state.extraJarAdded,
                onUndo: _doUndo,
                onRestart: _resetLevel,
                onAddJar: _requestExtraJar,
                onSettings: _openSettings,
                difficulty: state.level?.difficulty ?? LevelDifficulty.normal,
                compact: compactHud,
                packageColors: packageColors,
                packedColors: packedColors,
                poursLeft: state.poursLeft,
                order: state.order,
                orderStatus: state.orderStatus,
                orderPacked: state.packed,
                orderPoursLeft: state.order == null
                    ? null
                    : (state.order!.patience - state.poursUsed).clamp(0, 999),
                onHome: _confirmLeave,
              ),
            ),
            if (state.phase == GamePhase.loading)
              const Center(
                child: CircularProgressIndicator(color: GameConfig.brandAccent),
              ),
            if (state.level != null &&
                state.level!.difficulty != LevelDifficulty.normal &&
                state.phase != GamePhase.loading)
              LevelStartBanner(
                key: ValueKey('banner-${state.level!.id}'),
                difficulty: state.level!.difficulty,
              ),
            if (!widget.isDaily &&
                widget.level > 1 &&
                widget.level % GameConfig.levelsPerChapter == 1 &&
                state.phase != GamePhase.loading &&
                state.level?.intro == null)
              LevelStartBanner(
                key: ValueKey('chapter-${widget.level}'),
                difficulty: LevelDifficulty.normal,
                label:
                    'Chapter ${GameConfig.chapterIndex(widget.level) + 1}: '
                    '${GameConfig.chapterFor(widget.level).name}',
                colors: [
                  GameConfig.chapterFor(widget.level).glow,
                  GameConfig.chapterFor(widget.level).top,
                ],
              ),
            if (state.level?.intro != null && !_introDismissed)
              MechanicIntroOverlay(
                intro: state.level!.intro!,
                onDismiss: () => setState(() => _introDismissed = true),
              ),
            if (_showTutorial)
              TutorialOverlay(
                onDismiss: () {
                  setState(() => _showTutorial = false);
                  ref.read(analyticsServiceProvider).tutorialComplete();
                },
              ),
          ],
        ),
      ),
    );
  }
}
