import 'kitchen_state.dart';

/// Combines the kitchens of two saves during a cloud merge (pure Dart).
///
/// The cloud merge keeps the coin balance of the side that is ahead (the
/// "winner"). That balance has only paid for the ingredients the winner
/// itself settled. So:
///   - purchases, cooked recipes and seen celebrations are combined, never
///     removed;
///   - the winner's own settlements are kept as they are (no charge);
///   - every owned ingredient the winner has NOT settled is charged once
///     from the winner's balance, at the price of its main purchase record
///     (earliest time, then smallest id: the same on every phone). The
///     balance never goes below zero; any part that can't be taken is
///     recorded as a shortfall, and the ingredient still counts as settled.
///
/// The charge is always worked out from the winner's own data, so merging
/// the same two saves again, or merging the result once more, never charges
/// an ingredient twice.
abstract final class KitchenMerge {
  /// Returns the combined kitchen and the winner's coins after charges.
  static (KitchenState, int) merge({
    required KitchenState winner,
    required KitchenState loser,
    required int winnerCoins,
  }) {
    final purchases = <String, KitchenPurchase>{
      ...loser.purchases,
      ...winner.purchases,
    };
    final combined = KitchenState(purchases: purchases);
    final settled = <String, KitchenSettlement>{...winner.settled};
    var coins = winnerCoins < 0 ? 0 : winnerCoins;

    final owned = combined.ownedIngredients.toList()..sort();
    for (final ingredient in owned) {
      if (settled.containsKey(ingredient)) continue;
      final main = combined.mainPurchase(ingredient)!;
      final paid = main.price <= coins ? main.price : coins;
      coins -= paid;
      settled[ingredient] = KitchenSettlement(
        purchaseId: main.id,
        paid: paid,
        shortfall: main.price - paid,
      );
    }

    return (
      KitchenState(
        purchases: purchases,
        settled: settled,
        cooked: {...winner.cooked, ...loser.cooked},
        seen: {...winner.seen, ...loser.seen},
      ),
      coins,
    );
  }
}
