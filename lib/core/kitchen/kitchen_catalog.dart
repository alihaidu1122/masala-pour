import 'dart:convert';

/// One ingredient Dadi needs for a recipe.
class KitchenIngredient {
  /// Creates an ingredient.
  const KitchenIngredient({
    required this.id,
    required this.name,
    required this.price,
  });

  /// Stable id used in saves (never rename an existing one).
  final String id;

  /// Name shown to the player.
  final String name;

  /// Price in coins.
  final int price;
}

/// A recipe: its ingredients, in the order shown.
class KitchenRecipe {
  /// Creates a recipe.
  const KitchenRecipe({
    required this.id,
    required this.name,
    required this.ingredients,
  });

  /// Stable id used in saves.
  final String id;

  /// Name shown to the player.
  final String name;

  /// Ingredients in display order.
  final List<KitchenIngredient> ingredients;

  /// Total coins for every ingredient.
  int get totalPrice => ingredients.fold(0, (sum, i) => sum + i.price);
}

/// The recipes in the order they unlock, plus the kitchen's settings.
///
/// The defaults below are the approved first-release values. Remote Config
/// may override the prices (and turn the kitchen off) with a JSON string;
/// anything missing or out of range falls back to these defaults.
class KitchenCatalog {
  /// Creates a catalog.
  const KitchenCatalog({
    required this.recipes,
    this.enabled = true,
    this.unlockLevel = defaultUnlockLevel,
  });

  /// Levels the player must finish before the kitchen opens.
  static const int defaultUnlockLevel = 5;

  /// Lowest and highest price Remote Config may set.
  static const int minPrice = 1;

  /// See [minPrice].
  static const int maxPrice = 10000;

  /// Recipes in unlock order.
  final List<KitchenRecipe> recipes;

  /// Remote switch. When false the kitchen is hidden; saved progress stays.
  final bool enabled;

  /// The kitchen opens once the player has finished this many levels.
  final int unlockLevel;

  /// The approved first-release recipes and prices.
  static const KitchenCatalog defaults = KitchenCatalog(
    recipes: [
      KitchenRecipe(
        id: 'aloo_paratha',
        name: 'Aloo Paratha',
        ingredients: [
          KitchenIngredient(id: 'atta', name: 'Atta', price: 25),
          KitchenIngredient(id: 'aloo', name: 'Aloo', price: 30),
          KitchenIngredient(id: 'mirch', name: 'Mirch', price: 30),
          KitchenIngredient(id: 'ghee', name: 'Ghee', price: 35),
        ],
      ),
      KitchenRecipe(
        id: 'kheer',
        name: 'Kheer',
        ingredients: [
          KitchenIngredient(id: 'chawal', name: 'Chawal', price: 50),
          KitchenIngredient(id: 'doodh', name: 'Doodh', price: 55),
          KitchenIngredient(id: 'cheeni', name: 'Cheeni', price: 55),
          KitchenIngredient(id: 'elaichi', name: 'Elaichi', price: 80),
        ],
      ),
      KitchenRecipe(
        id: 'chicken_biryani',
        name: 'Chicken Biryani',
        ingredients: [
          KitchenIngredient(id: 'basmati', name: 'Basmati', price: 70),
          KitchenIngredient(id: 'pyaz', name: 'Pyaz', price: 70),
          KitchenIngredient(id: 'dahi', name: 'Dahi', price: 90),
          KitchenIngredient(id: 'chicken', name: 'Chicken', price: 100),
          KitchenIngredient(id: 'masala', name: 'Masala', price: 120),
        ],
      ),
    ],
  );

  /// Finds an ingredient and its recipe, or null.
  (KitchenRecipe, KitchenIngredient)? find(String ingredientId) {
    for (final r in recipes) {
      for (final i in r.ingredients) {
        if (i.id == ingredientId) return (r, i);
      }
    }
    return null;
  }

  /// Finds a recipe by id, or null.
  KitchenRecipe? recipe(String id) {
    for (final r in recipes) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// Price of [ingredientId] in this catalog, or null if unknown.
  int? priceOf(String ingredientId) => find(ingredientId)?.$2.price;

  /// Applies Remote Config values to [defaults].
  ///
  /// [pricesJson] is a JSON object of ingredient id → price, e.g.
  /// `{"atta": 20, "masala": 110}`. Unknown ids, non-integers and prices
  /// outside [minPrice]..[maxPrice] are ignored. A broken string keeps all
  /// default prices. Recipes and ingredients themselves never change
  /// remotely, so saves always match the app.
  static KitchenCatalog fromRemote({
    required bool enabled,
    String? pricesJson,
    int? unlockLevel,
  }) {
    Map<String, Object?> prices = const {};
    if (pricesJson != null && pricesJson.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(pricesJson);
        if (decoded is Map) prices = decoded.cast<String, Object?>();
      } catch (_) {
        prices = const {};
      }
    }
    int priceFor(KitchenIngredient i) {
      final v = prices[i.id];
      if (v is int && v >= minPrice && v <= maxPrice) return v;
      return i.price;
    }

    final level = unlockLevel;
    return KitchenCatalog(
      enabled: enabled,
      unlockLevel: level != null && level >= 1 && level <= 300
          ? level
          : defaultUnlockLevel,
      recipes: [
        for (final r in defaults.recipes)
          KitchenRecipe(
            id: r.id,
            name: r.name,
            ingredients: [
              for (final i in r.ingredients)
                KitchenIngredient(id: i.id, name: i.name, price: priceFor(i)),
            ],
          ),
      ],
    );
  }
}
