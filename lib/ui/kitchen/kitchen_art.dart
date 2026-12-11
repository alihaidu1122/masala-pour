/// Paths to Dadi's Kitchen art in `assets/kitchen/`.
abstract final class KitchenArt {
  static const String _dir = 'assets/kitchen';

  /// The kitchen background (756 × 1344).
  static const String background = '$_dir/kitchen_bg.webp';

  /// The family dining cloth (meal scene).
  static const String dining = '$_dir/dining_scene.webp';

  /// Round button icon: Moti in the copper pot.
  static const String icon = '$_dir/kitchen_icon.webp';

  /// Moti's poses.
  static const String motiIdle = '$_dir/moti_idle.webp';
  static const String motiBlink = '$_dir/moti_blink.webp';
  static const String motiHappy = '$_dir/moti_happy.webp';
  static const String motiCurious = '$_dir/moti_curious.webp';
  static const String motiEat1 = '$_dir/moti_eat1.webp';
  static const String motiEat2 = '$_dir/moti_eat2.webp';
  static const String motiSleep = '$_dir/moti_sleep.webp';

  /// Dadi.
  static const String dadi = '$_dir/dadi_ref.webp';
  static const String dadiLaugh = '$_dir/dadi_laugh.webp';
  static const String dadiRemember = '$_dir/dadi_remember.webp';
  static const String dadiCook = '$_dir/dadi_cook.webp';

  /// Room items.
  static const String mat = '$_dir/prop_mat.webp';
  static const String cushion = '$_dir/prop_cushion.webp';
  static const String yarn = '$_dir/prop_yarn.webp';
  static const String windowSeat = '$_dir/prop_window_seat.webp';
  static const String lantern = '$_dir/prop_lantern.webp';
  static const String catHouse = '$_dir/prop_cat_house.webp';

  /// Picture for an ingredient id.
  static String ingredient(String id) => '$_dir/ing_$id.webp';

  /// Finished dish for a recipe id.
  static String dish(String recipeId) => switch (recipeId) {
    'aloo_paratha' => '$_dir/dish_paratha.webp',
    'kheer' => '$_dir/dish_kheer.webp',
    _ => '$_dir/dish_biryani.webp',
  };

  /// Moti's treat after a recipe.
  static String treat(String recipeId) => switch (recipeId) {
    'aloo_paratha' => '$_dir/treat_milk.webp',
    'kheer' => '$_dir/treat_biscuit.webp',
    _ => '$_dir/treat_chicken.webp',
  };

  /// What the room gains after a recipe, in words.
  static String roomGift(String recipeId) => switch (recipeId) {
    'aloo_paratha' => 'a soft cushion and a yarn ball',
    'kheer' => 'a window seat and a warm lantern',
    _ => 'his very own little house',
  };

  /// Every picture, for precaching.
  static const List<String> scene = [
    background,
    motiIdle,
    motiBlink,
    motiHappy,
    dadi,
    mat,
    cushion,
    yarn,
    windowSeat,
    lantern,
    catHouse,
  ];
}
