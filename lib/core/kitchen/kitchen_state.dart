import 'dart:convert';

/// One ingredient purchase. Kept forever, even after the ingredient is
/// cooked, so other phones can always tell it was bought.
class KitchenPurchase {
  /// Creates a purchase record.
  const KitchenPurchase({
    required this.id,
    required this.ingredient,
    required this.recipe,
    required this.price,
    required this.timeMs,
  });

  /// Unique, random purchase id.
  final String id;

  /// Ingredient id.
  final String ingredient;

  /// Recipe id.
  final String recipe;

  /// Price paid at the time, in coins.
  final int price;

  /// When it was bought (milliseconds since epoch, device clock).
  final int timeMs;

  /// JSON form.
  Map<String, Object> toJson() => {
    'i': ingredient,
    'r': recipe,
    'p': price,
    't': timeMs,
  };

  /// Parses one record, or null when it is damaged.
  static KitchenPurchase? fromJson(String id, Object? json) {
    if (json is! Map) return null;
    final i = json['i'], r = json['r'], p = json['p'], t = json['t'];
    if (i is! String || r is! String || p is! int || t is! int || p < 0) {
      return null;
    }
    return KitchenPurchase(
      id: id,
      ingredient: i,
      recipe: r,
      price: p,
      timeMs: t,
    );
  }

  /// Orders purchases so every phone picks the same "main" record for an
  /// ingredient: earliest time first, then the smaller id.
  static int compare(KitchenPurchase a, KitchenPurchase b) {
    final t = a.timeMs.compareTo(b.timeMs);
    return t != 0 ? t : a.id.compareTo(b.id);
  }
}

/// How an ingredient was paid for in THIS save's coin balance.
///
/// [paid] coins came out of the balance; [shortfall] is the part of the
/// price that could not be taken because the balance would have gone below
/// zero (only possible when merging two phones). Either way the ingredient
/// is "settled": it is never charged again in this balance.
class KitchenSettlement {
  /// Creates a settlement.
  const KitchenSettlement({
    required this.purchaseId,
    required this.paid,
    required this.shortfall,
  });

  /// The purchase record this settlement is for.
  final String purchaseId;

  /// Coins taken from the balance.
  final int paid;

  /// Coins that could not be taken.
  final int shortfall;

  /// JSON form.
  Map<String, Object> toJson() => {'id': purchaseId, 'p': paid, 's': shortfall};

  /// Parses one settlement, or null when it is damaged.
  static KitchenSettlement? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], p = json['p'], s = json['s'];
    if (id is! String || p is! int || s is! int || p < 0 || s < 0) return null;
    return KitchenSettlement(purchaseId: id, paid: p, shortfall: s);
  }
}

/// Everything Dadi's Kitchen saves. Stored as one JSON string under
/// [KitchenState.saveKey], so it is written in a single step.
///
/// Every part only ever grows: purchases, settlements, cooked recipes and
/// seen celebrations are never removed, which makes merging two phones safe.
class KitchenState {
  /// Creates a kitchen state.
  const KitchenState({
    this.purchases = const {},
    this.settled = const {},
    this.cooked = const {},
    this.seen = const {},
  });

  /// Save key in the local save and the cloud backup.
  static const String saveKey = 'kitchen_state';

  /// Current save format.
  static const int version = 3;

  /// Empty kitchen.
  static const KitchenState empty = KitchenState();

  /// Purchase id → purchase.
  final Map<String, KitchenPurchase> purchases;

  /// Ingredient id → how this balance paid for it.
  final Map<String, KitchenSettlement> settled;

  /// Recipe ids that have been cooked.
  final Set<String> cooked;

  /// Celebrations already shown (e.g. "cook:kheer", "room:lantern").
  final Set<String> seen;

  /// Ingredient ids that have at least one purchase.
  Set<String> get ownedIngredients => {
    for (final p in purchases.values) p.ingredient,
  };

  /// Whether [ingredientId] has been bought.
  bool owns(String ingredientId) =>
      purchases.values.any((p) => p.ingredient == ingredientId);

  /// The main purchase record for [ingredientId] (earliest, then lowest id),
  /// or null. Every phone picks the same one.
  KitchenPurchase? mainPurchase(String ingredientId) {
    KitchenPurchase? best;
    for (final p in purchases.values) {
      if (p.ingredient != ingredientId) continue;
      if (best == null || KitchenPurchase.compare(p, best) < 0) best = p;
    }
    return best;
  }

  /// Returns a copy with the given parts replaced.
  KitchenState copyWith({
    Map<String, KitchenPurchase>? purchases,
    Map<String, KitchenSettlement>? settled,
    Set<String>? cooked,
    Set<String>? seen,
  }) => KitchenState(
    purchases: purchases ?? this.purchases,
    settled: settled ?? this.settled,
    cooked: cooked ?? this.cooked,
    seen: seen ?? this.seen,
  );

  /// Encodes for saving. Keys are sorted so equal states give equal text.
  String encode() {
    final pIds = purchases.keys.toList()..sort();
    final sIds = settled.keys.toList()..sort();
    return jsonEncode({
      'v': version,
      'purchases': {for (final id in pIds) id: purchases[id]!.toJson()},
      'settled': {for (final id in sIds) id: settled[id]!.toJson()},
      'cooked': cooked.toList()..sort(),
      'seen': seen.toList()..sort(),
    });
  }

  /// Decodes a saved string. Missing or damaged data gives [empty]; single
  /// damaged entries are skipped so the rest of the progress is kept.
  static KitchenState decode(Object? raw) {
    if (raw is! String || raw.isEmpty) return empty;
    Object? json;
    try {
      json = jsonDecode(raw);
    } catch (_) {
      return empty;
    }
    if (json is! Map) return empty;
    final purchases = <String, KitchenPurchase>{};
    final pj = json['purchases'];
    if (pj is Map) {
      for (final e in pj.entries) {
        final p = KitchenPurchase.fromJson('${e.key}', e.value);
        if (p != null) purchases[p.id] = p;
      }
    }
    final settled = <String, KitchenSettlement>{};
    final sj = json['settled'];
    if (sj is Map) {
      for (final e in sj.entries) {
        final s = KitchenSettlement.fromJson(e.value);
        if (s != null) settled['${e.key}'] = s;
      }
    }
    Set<String> strings(Object? v) => v is List
        ? {
            for (final e in v)
              if (e is String) e,
          }
        : <String>{};
    return KitchenState(
      purchases: purchases,
      settled: settled,
      cooked: strings(json['cooked']),
      seen: strings(json['seen']),
    );
  }
}
