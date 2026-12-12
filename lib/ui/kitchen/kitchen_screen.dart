import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics_service.dart';

import '../../app.dart';
import '../../config/game_config.dart';
import '../../core/kitchen/kitchen_catalog.dart';
import '../../core/kitchen/kitchen_controller.dart';
import '../widgets/coin_widgets.dart';
import '../widgets/game_ui.dart';
import 'kitchen_art.dart';
import 'kitchen_buy_sheet.dart';
import 'kitchen_cook_dialog.dart';
import 'kitchen_intro_dialog.dart';
import 'kitchen_widgets.dart';

/// Dadi's Kitchen: Moti's corner, the room he has earned so far, Dadi's
/// words, and the recipe being gathered.
class KitchenScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const KitchenScreen({super.key});

  @override
  ConsumerState<KitchenScreen> createState() => _KitchenScreenState();
}

class _KitchenScreenState extends ConsumerState<KitchenScreen> {
  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    for (final a in KitchenArt.scene) {
      precacheImage(AssetImage(a), context);
    }
  }

  @override
  void initState() {
    super.initState();
    // A cooked recipe whose celebration was never seen (app closed during
    // it) replays once when the kitchen opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(analyticsServiceProvider)
          .kitchenOpen(cooked: ref.read(kitchenProvider).state.cooked.length);
      _replayMissed();
    });
  }

  Future<void> _replayMissed() async {
    if (!mounted) return;
    await KitchenIntroDialog.showIfNew(context, ref);
    if (!mounted) return;
    final view = ref.read(kitchenProvider);
    for (final r in view.catalog.recipes) {
      if (view.state.cooked.contains(r.id) &&
          !view.state.seen.contains(KitchenCookDialog.seenKey(r.id))) {
        await KitchenCookDialog.show(context, ref, r);
        return;
      }
    }
  }

  Future<void> _cook(KitchenRecipe recipe) async {
    final result = await ref.read(kitchenProvider.notifier).cook(recipe.id);
    if (!mounted) return;
    if (result == KitchenCookResult.cooked) {
      ref.read(analyticsServiceProvider).kitchenCook(recipe.id);
      await KitchenCookDialog.show(context, ref, recipe);
    } else if (result == KitchenCookResult.saveFailed) {
      _toast("Couldn't save. Please try again.");
    }
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(kitchenProvider);
    final recipe = view.currentRecipe;
    return Scaffold(
      backgroundColor: GameConfig.bgDeep,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _KitchenScene(
                  cookedCount: view.state.cooked.length,
                  dadiLine: _dadiLine(view),
                  dadiCooking: recipe != null && view.readyToCook(recipe),
                ),
                SafeArea(
                  bottom: false,
                  child: Column(children: [_Header(coins: view.coins)]),
                ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: GameConfig.panel,
              border: Border(
                top: BorderSide(color: GameConfig.panelBorder, width: 2),
              ),
              boxShadow: [BoxShadow(blurRadius: 18, color: Color(0x88000000))],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: recipe == null
                    ? const _AllDone()
                    : _RecipeCard(
                        view: view,
                        recipe: recipe,
                        onIngredient: (i) =>
                            KitchenBuySheet.show(context, i.id),
                        onCook: () => _cook(recipe),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _dadiLine(KitchenView view) {
    final r = view.currentRecipe;
    if (r == null) {
      return 'Every recipe is cooked! Moti has his own little house now. '
          'New recipes are coming soon, beta.';
    }
    final owned = view.ownedCount(r);
    final left = r.ingredients.length - owned;
    if (left == 0) return 'Everything is here! Shall we cook ${r.name}?';
    if (owned == 0) {
      return view.state.cooked.isEmpty
          ? 'Beta, let\'s make ${r.name} for the family! '
                'Tap an ingredient to buy it.'
          : 'What a feast that was! Next: ${r.name}. '
                'Moti is already sniffing around.';
    }
    return '$left more for ${r.name}. Moti is waiting patiently!';
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.coins});
  final int coins;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 14, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: GameConfig.textLight,
              shadows: [Shadow(blurRadius: 6, color: Colors.black54)],
            ),
          ),
          const Expanded(
            child: Text(
              "Dadi's Kitchen",
              style: TextStyle(
                color: GameConfig.textLight,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                shadows: [Shadow(blurRadius: 8, color: Colors.black87)],
              ),
            ),
          ),
          CoinPill(
            amount: coins,
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.shop),
          ),
        ],
      ),
    );
  }
}

/// Dadi's portrait with a speech bubble.
/// Dadi's speech bubble, with its tail pointing down-right at her.
class _DadiSays extends StatelessWidget {
  const _DadiSays({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: Container(
        key: ValueKey(text),
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
        decoration: BoxDecoration(
          color: const Color(0xF5FFF8E7),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(4),
          ),
          border: Border.all(color: const Color(0xFFE2C48A)),
          boxShadow: const [BoxShadow(blurRadius: 8, color: Color(0x55000000))],
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Color(0xFF4A2A10),
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
        ),
      ),
    );
  }
}

/// The painted kitchen, the room items earned so far, and Moti.
class _KitchenScene extends StatelessWidget {
  const _KitchenScene({
    required this.cookedCount,
    required this.dadiLine,
    required this.dadiCooking,
  });

  /// What Dadi is saying.
  final String dadiLine;

  /// Dadi stirs her pot when a dish is ready to cook.
  final bool dadiCooking;

  /// Recipes cooked so far (0–3): each one adds to Moti's corner.
  final int cookedCount;

  static const Size _bg = Size(756, 1344);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // Same maths as BoxFit.cover with bottom alignment, so items stay
        // on the painted floor and window at any screen size.
        final scale = [
          box.maxWidth / _bg.width,
          box.maxHeight / _bg.height,
        ].reduce((a, b) => a > b ? a : b);
        final w = _bg.width * scale;
        final h = _bg.height * scale;
        final dx = (box.maxWidth - w) / 2;
        final dy = box.maxHeight - h;

        /// Places [child] with its bottom-centre at a point of the painting,
        /// [width] as a fraction of the painting's width.
        Widget at(double fx, double fy, double width, Widget child) {
          final pw = w * width;
          return Positioned(
            left: dx + fx * w - pw / 2,
            bottom: box.maxHeight - (dy + fy * h),
            width: pw,
            child: child,
          );
        }

        Widget img(String path) => Image.asset(path, fit: BoxFit.contain);

        final hasHouse = cookedCount >= 3;
        // Dadi stands about two-thirds of the scene's height at most.
        final dadiW = (box.maxWidth * 0.5).clamp(0.0, box.maxHeight * 0.5);
        final dadiH = dadiW * 760 / 522;
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: Image.asset(
                KitchenArt.background,
                fit: BoxFit.cover,
                alignment: Alignment.bottomCenter,
              ),
            ),
            // Recipe 2: window seat under the window, lantern on the sill.
            if (cookedCount >= 2) ...[
              at(0.23, 0.705, 0.40, img(KitchenArt.windowSeat)),
              at(0.40, 0.515, 0.09, img(KitchenArt.lantern)),
            ],
            // Recipe 3: Moti's own house.
            if (hasHouse) at(0.17, 0.83, 0.32, img(KitchenArt.catHouse)),
            // Start: a bare mat. Recipe 1: a cushion and a yarn ball.
            if (cookedCount == 0)
              at(0.27, 0.86, 0.44, img(KitchenArt.mat))
            else ...[
              at(hasHouse ? 0.40 : 0.26, 0.865, 0.34, img(KitchenArt.cushion)),
              at(hasHouse ? 0.58 : 0.47, 0.895, 0.10, img(KitchenArt.yarn)),
            ],
            at(
              hasHouse ? 0.40 : 0.26,
              cookedCount == 0 ? 0.835 : 0.83,
              0.30,
              const MotiSprite(),
            ),
            // Dadi at her stove, in front of everything.
            Positioned(
              right: -box.maxWidth * 0.04,
              bottom: 0,
              width: dadiW,
              height: dadiH,
              child: DadiFigure(cooking: dadiCooking),
            ),
            // Her speech bubble, beside her head.
            Positioned(
              left: 12,
              right: dadiW * 0.45,
              bottom: dadiH * 1.0,
              child: _DadiSays(text: dadiLine),
            ),
          ],
        );
      },
    );
  }
}

/// The recipe being gathered: its ingredients, and Cook when ready.
class _RecipeCard extends StatelessWidget {
  const _RecipeCard({
    required this.view,
    required this.recipe,
    required this.onIngredient,
    required this.onCook,
  });

  final KitchenView view;
  final KitchenRecipe recipe;
  final ValueChanged<KitchenIngredient> onIngredient;
  final VoidCallback onCook;

  @override
  Widget build(BuildContext context) {
    final owned = view.ownedCount(recipe);
    final total = recipe.ingredients.length;
    final ready = view.readyToCook(recipe);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Image.asset(KitchenArt.dish(recipe.id), width: 46, height: 46),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recipe.name,
                    style: const TextStyle(
                      color: GameConfig.textLight,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'Recipe ${view.catalog.recipes.indexOf(recipe) + 1} '
                    'of ${view.catalog.recipes.length}',
                    style: const TextStyle(
                      color: GameConfig.textMuted,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '$owned / $total',
              style: const TextStyle(
                color: GameConfig.brandAccent,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final i in recipe.ingredients)
              Expanded(
                child: _IngredientSlot(
                  ingredient: i,
                  owned: view.state.owns(i.id),
                  affordable: view.coins >= i.price,
                  onTap: () => onIngredient(i),
                ),
              ),
          ],
        ),
        if (ready) ...[
          const SizedBox(height: 10),
          Pulsing(
            child: CandyButton(
              label: 'Cook ${recipe.name}',
              height: 54,
              fontSize: 20,
              color: CandyColor.orange,
              icon: const Icon(
                Icons.local_fire_department_rounded,
                color: Colors.white,
                size: 26,
              ),
              onPressed: onCook,
            ),
          ),
        ],
      ],
    );
  }
}

class _IngredientSlot extends StatelessWidget {
  const _IngredientSlot({
    required this.ingredient,
    required this.owned,
    required this.affordable,
    required this.onTap,
  });

  final KitchenIngredient ingredient;
  final bool owned;
  final bool affordable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pic = Image.asset(
      KitchenArt.ingredient(ingredient.id),
      width: 44,
      height: 44,
      fit: BoxFit.contain,
    );
    return Semantics(
      button: !owned,
      label: owned
          ? '${ingredient.name}, bought'
          : '${ingredient.name}, ${ingredient.price} coins',
      child: GestureDetector(
        onTap: owned ? null : onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: owned
                        ? const Color(0xFFFFF1C2)
                        : const Color(0x26FFFFFF),
                    border: Border.all(
                      color: owned
                          ? GameConfig.brandAccent
                          : (affordable
                                ? const Color(0xFF8CF5C8)
                                : const Color(0x55FFFFFF)),
                      width: owned || affordable ? 2.5 : 1.5,
                    ),
                  ),
                  child: owned || affordable
                      ? pic
                      : Opacity(
                          opacity: 0.55,
                          child: ColorFiltered(
                            colorFilter: const ColorFilter.matrix([
                              0.5, 0.4, 0.1, 0, 0, //
                              0.3, 0.6, 0.1, 0, 0,
                              0.3, 0.4, 0.3, 0, 0,
                              0, 0, 0, 1, 0,
                            ]),
                            child: pic,
                          ),
                        ),
                ),
                if (owned)
                  const Positioned(
                    right: -2,
                    top: -2,
                    child: CircleAvatar(
                      radius: 10,
                      backgroundColor: Color(0xFF3FAE2A),
                      child: Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              ingredient.name,
              style: const TextStyle(
                color: GameConfig.textLight,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (!owned)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CoinIcon(size: 13),
                  const SizedBox(width: 2),
                  Text(
                    '${ingredient.price}',
                    style: TextStyle(
                      color: affordable
                          ? GameConfig.brandAccent
                          : GameConfig.textMuted,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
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

class _AllDone extends StatelessWidget {
  const _AllDone();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(
            Icons.emoji_events_rounded,
            color: GameConfig.brandAccent,
            size: 40,
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'All recipes cooked! New recipes are coming in a future update.',
              style: TextStyle(
                color: GameConfig.textLight,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
