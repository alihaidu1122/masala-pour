import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_service.dart';
import '../cloud/cloud_save_service.dart';
import '../storage/progress_provider.dart';
import '../storage/save_lock.dart';
import '../storage/save_service.dart';
import 'reward_rules.dart';

/// Coin balance plus today's login-reward status.
class WalletState {
  /// Creates a wallet snapshot.
  const WalletState({
    required this.coins,
    required this.canClaimLogin,
    required this.loginDay,
  });

  /// Coins the player has.
  final int coins;

  /// Whether today's login reward is waiting.
  final bool canClaimLogin;

  /// Streak day (1–7) shown in the login calendar.
  final int loginDay;
}

/// Owns the coin balance and reward claims; writes through to [SaveService].
class WalletNotifier extends Notifier<WalletState> {
  /// Clock override for tests.
  DateTime Function() now = DateTime.now;

  SaveService get _svc => ref.read(saveServiceProvider);

  @override
  WalletState build() {
    // Refresh when a cloud save is merged in after this was built.
    final cloud = CloudSaveService.instance.mergeCount;
    void refresh() => ref.invalidateSelf();
    cloud.addListener(refresh);
    ref.onDispose(() => cloud.removeListener(refresh));
    return _snapshot();
  }

  WalletState _snapshot() {
    final status = RewardRules.loginStatus(
      today: now(),
      lastClaim: _svc.loginLastClaim,
      lastDay: _svc.loginDay,
    );
    return WalletState(
      coins: _svc.coins,
      canClaimLogin: status.canClaim,
      loginDay: status.day,
    );
  }

  AnalyticsService get _analytics => ref.read(analyticsServiceProvider);

  /// Adds [amount] coins.
  Future<void> add(int amount, {String source = 'game'}) async {
    if (amount <= 0) return;
    await SaveLock.run(() => _svc.setCoins(_svc.coins + amount));
    state = _snapshot();
    _analytics.coinsEarned(amount: amount, source: source);
  }

  /// Spends [amount] coins if the balance allows. Returns success.
  Future<bool> trySpend(int amount, {String sink = 'helper'}) async {
    final spent = await SaveLock.run(() async {
      if (_svc.coins < amount) return false;
      await _svc.setCoins(_svc.coins - amount);
      return true;
    });
    if (!spent) return false;
    state = _snapshot();
    _analytics.coinsSpent(amount: amount, sink: sink);
    return true;
  }

  /// Claims today's login reward. Returns the coins granted (0 if none).
  Future<int> claimLogin() async {
    final claim = await SaveLock.run(() async {
      final status = RewardRules.loginStatus(
        today: now(),
        lastClaim: _svc.loginLastClaim,
        lastDay: _svc.loginDay,
      );
      if (!status.canClaim) return null;
      final amount = RewardRules.loginRewards[status.day - 1];
      await _svc.recordLoginClaim(now(), status.day);
      await _svc.setCoins(_svc.coins + amount);
      return (day: status.day, amount: amount);
    });
    if (claim == null) return 0;
    final (:day, :amount) = claim;
    state = _snapshot();
    _analytics.loginRewardClaimed(day: day, amount: amount);
    _analytics.coinsEarned(amount: amount, source: 'login');
    return amount;
  }

  /// Opens the chest for [chapterIndex] once. Returns coins (0 if opened).
  Future<int> claimChest(int chapterIndex) async {
    final amount = await SaveLock.run(() async {
      if (_svc.chestsClaimed.contains(chapterIndex)) return 0;
      final amount = RewardRules.chapterChestCoins(chapterIndex);
      await _svc.markChestClaimed(chapterIndex);
      await _svc.setCoins(_svc.coins + amount);
      return amount;
    });
    if (amount == 0) return 0;
    state = _snapshot();
    _analytics.chapterChestClaimed(chapter: chapterIndex, amount: amount);
    _analytics.coinsEarned(amount: amount, source: 'chapter_chest');
    return amount;
  }

  /// Pays Daily Challenge coins once per [dateKey]; [amount] grows with the
  /// streak (see [RewardRules.dailyCoinsForStreak]). Returns coins granted.
  Future<int> claimDailyChallenge(
    String dateKey, {
    int amount = RewardRules.dailyChallengeCoins,
  }) async {
    final paid = await SaveLock.run(() async {
      if (_svc.dailyCoinsPaid(dateKey)) return false;
      await _svc.markDailyCoinsPaid(dateKey);
      await _svc.setCoins(_svc.coins + amount);
      return true;
    });
    if (!paid) return 0;
    state = _snapshot();
    _analytics.coinsEarned(amount: amount, source: 'daily_challenge');
    return amount;
  }
}

/// Provides the [WalletNotifier].
final walletProvider = NotifierProvider<WalletNotifier, WalletState>(
  WalletNotifier.new,
);
