import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/cloud_save_service.dart';
import '../monitoring/error_reporter.dart';
import '../remote_config/remote_config_service.dart';
import '../rewards/wallet_provider.dart';
import '../storage/save_lock.dart';
import '../storage/save_service.dart';
import 'kitchen_catalog.dart';
import 'kitchen_state.dart';
import 'kitchen_transactions.dart';

/// Result of trying to buy an ingredient.
enum KitchenBuyResult {
  /// Bought and saved.
  bought,

  /// Already owned (for example a double tap): nothing charged.
  alreadyOwned,

  /// Not enough coins: nothing charged.
  notEnoughCoins,

  /// The recipe isn't open yet, the kitchen is locked or switched off.
  notAvailable,

  /// The save failed: nothing charged, or finished at the next launch.
  saveFailed,
}

/// Result of trying to cook a recipe.
enum KitchenCookResult {
  /// Cooked and saved.
  cooked,

  /// Already cooked: nothing changed.
  alreadyCooked,

  /// Some ingredients are missing, or the recipe isn't open yet.
  notReady,

  /// The save failed.
  saveFailed,
}

/// What the kitchen screens show.
class KitchenView {
  /// Creates a view.
  const KitchenView({
    required this.catalog,
    required this.state,
    required this.coins,
    required this.unlocked,
  });

  /// Recipes and prices.
  final KitchenCatalog catalog;

  /// Saved progress.
  final KitchenState state;

  /// Current balance.
  final int coins;

  /// Whether the player has finished enough levels.
  final bool unlocked;

  /// Whether the kitchen should be shown at all.
  bool get visible => catalog.enabled && unlocked;

  /// The recipe being worked on now (first one not cooked), or null when
  /// every recipe is done.
  KitchenRecipe? get currentRecipe {
    for (final r in catalog.recipes) {
      if (!state.cooked.contains(r.id)) return r;
    }
    return null;
  }

  /// Whether [recipe] is open (every earlier recipe has been cooked).
  bool isOpen(KitchenRecipe recipe) {
    for (final r in catalog.recipes) {
      if (r.id == recipe.id) return true;
      if (!state.cooked.contains(r.id)) return false;
    }
    return false;
  }

  /// Ingredients of [recipe] already bought.
  int ownedCount(KitchenRecipe recipe) =>
      recipe.ingredients.where((i) => state.owns(i.id)).length;

  /// Whether every ingredient of [recipe] is bought and it isn't cooked.
  bool readyToCook(KitchenRecipe recipe) =>
      !state.cooked.contains(recipe.id) &&
      ownedCount(recipe) == recipe.ingredients.length;

  /// The cheapest ingredient still to buy for the current recipe, or null.
  KitchenIngredient? get nextIngredient {
    final r = currentRecipe;
    if (r == null) return null;
    KitchenIngredient? best;
    for (final i in r.ingredients) {
      if (state.owns(i.id)) continue;
      if (best == null || i.price < best.price) best = i;
    }
    return best;
  }
}

/// Buys ingredients and cooks recipes. Every change goes through
/// [KitchenTransactions], so coins and kitchen are always saved together.
class KitchenController extends Notifier<KitchenView> {
  final Random _random = Random.secure();

  SaveService get _save => SaveService.instance;

  @override
  KitchenView build() {
    // Refresh after a cloud merge and whenever the balance changes.
    ref.watch(walletProvider);
    final cloud = CloudSaveService.instance.mergeCount;
    void refresh() => ref.invalidateSelf();
    cloud.addListener(refresh);
    ref.onDispose(() => cloud.removeListener(refresh));
    return _read();
  }

  KitchenCatalog get _catalog => ref.read(remoteConfigProvider).kitchen;

  KitchenView _read() {
    final catalog = _catalog;
    return KitchenView(
      catalog: catalog,
      state: KitchenState.decode(_save.kitchenStateRaw),
      coins: _save.coins,
      unlocked:
          _save.campaignComplete || _save.currentLevel > catalog.unlockLevel,
    );
  }

  /// Buys [ingredientId] for its current price.
  Future<KitchenBuyResult> buy(String ingredientId) async {
    final result = await SaveLock.run(() async {
      final view = _read();
      final found = view.catalog.find(ingredientId);
      if (found == null || !view.visible) return KitchenBuyResult.notAvailable;
      final (recipe, ingredient) = found;
      if (!view.isOpen(recipe)) return KitchenBuyResult.notAvailable;
      if (view.state.owns(ingredientId)) return KitchenBuyResult.alreadyOwned;
      if (view.coins < ingredient.price) {
        return KitchenBuyResult.notEnoughCoins;
      }
      final id = _newPurchaseId();
      final next = view.state.copyWith(
        purchases: {
          ...view.state.purchases,
          id: KitchenPurchase(
            id: id,
            ingredient: ingredientId,
            recipe: recipe.id,
            price: ingredient.price,
            timeMs: DateTime.now().millisecondsSinceEpoch,
          ),
        },
        settled: {
          ...view.state.settled,
          ingredientId: KitchenSettlement(
            purchaseId: id,
            paid: ingredient.price,
            shortfall: 0,
          ),
        },
      );
      try {
        await KitchenTransactions.instance.commit(
          op: 'purchase',
          coins: view.coins - ingredient.price,
          kitchen: next.encode(),
        );
        return KitchenBuyResult.bought;
      } catch (e, st) {
        ErrorReporter.recordNonFatal(e, st, reason: 'kitchen_buy_failed');
        return KitchenBuyResult.saveFailed;
      }
    });
    _refresh();
    return result;
  }

  /// Cooks [recipeId] once all its ingredients are bought.
  Future<KitchenCookResult> cook(String recipeId) async {
    final result = await SaveLock.run(() async {
      final view = _read();
      final recipe = view.catalog.recipe(recipeId);
      if (recipe == null || !view.visible || !view.isOpen(recipe)) {
        return KitchenCookResult.notReady;
      }
      if (view.state.cooked.contains(recipeId)) {
        return KitchenCookResult.alreadyCooked;
      }
      if (!view.readyToCook(recipe)) return KitchenCookResult.notReady;
      final next = view.state.copyWith(
        cooked: {...view.state.cooked, recipeId},
      );
      try {
        await KitchenTransactions.instance.commit(
          op: 'cook',
          coins: view.coins,
          kitchen: next.encode(),
        );
        return KitchenCookResult.cooked;
      } catch (e, st) {
        ErrorReporter.recordNonFatal(e, st, reason: 'kitchen_cook_failed');
        return KitchenCookResult.saveFailed;
      }
    });
    _refresh();
    return result;
  }

  /// Remembers that a celebration ([key], e.g. "cook:kheer") was shown, so
  /// an interrupted one replays and a finished one doesn't.
  Future<void> markSeen(String key) async {
    await SaveLock.run(() async {
      final view = _read();
      if (view.state.seen.contains(key)) return;
      final next = view.state.copyWith(seen: {...view.state.seen, key});
      try {
        await KitchenTransactions.instance.commit(
          op: 'seen',
          coins: view.coins,
          kitchen: next.encode(),
        );
      } catch (e, st) {
        ErrorReporter.recordNonFatal(e, st, reason: 'kitchen_seen_failed');
      }
    });
    _refresh();
  }

  void _refresh() {
    state = _read();
    ref.invalidate(walletProvider);
  }

  String _newPurchaseId() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}

/// Provides the [KitchenController].
final kitchenProvider = NotifierProvider<KitchenController, KitchenView>(
  KitchenController.new,
);
