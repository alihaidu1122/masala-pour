import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics_service.dart';

import '../../app.dart';
import '../../config/game_config.dart';
import '../../core/kitchen/kitchen_controller.dart';
import '../../core/storage/save_service.dart';
import '../widgets/coin_widgets.dart';
import '../widgets/game_ui.dart';
import 'kitchen_art.dart';

/// Bottom sheet to buy one ingredient.
class KitchenBuySheet extends ConsumerStatefulWidget {
  const KitchenBuySheet._(this.ingredientId);

  /// The ingredient on offer.
  final String ingredientId;

  /// Opens the sheet for [ingredientId].
  static Future<void> show(BuildContext context, String ingredientId) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => KitchenBuySheet._(ingredientId),
    );
  }

  @override
  ConsumerState<KitchenBuySheet> createState() => _KitchenBuySheetState();
}

class _KitchenBuySheetState extends ConsumerState<KitchenBuySheet> {
  bool _busy = false;

  Future<void> _buy() async {
    setState(() => _busy = true);
    final result = await ref
        .read(kitchenProvider.notifier)
        .buy(widget.ingredientId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == KitchenBuyResult.bought) {
      final view = ref.read(kitchenProvider);
      ref
          .read(analyticsServiceProvider)
          .kitchenBuy(
            ingredient: widget.ingredientId,
            price: view.catalog.priceOf(widget.ingredientId) ?? 0,
          );
    }
    switch (result) {
      case KitchenBuyResult.bought:
      case KitchenBuyResult.alreadyOwned:
        Navigator.of(context).pop();
      case KitchenBuyResult.saveFailed:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't save. Nothing was charged.")),
        );
      case KitchenBuyResult.notEnoughCoins:
      case KitchenBuyResult.notAvailable:
        break;
    }
  }

  void _playLevel() {
    final level = SaveService.instance.currentLevel;
    Navigator.of(context)
      ..pop()
      ..pushNamed(AppRoutes.game, arguments: level);
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(kitchenProvider);
    final found = view.catalog.find(widget.ingredientId);
    if (found == null) return const SizedBox.shrink();
    final (recipe, ingredient) = found;
    final missing = ingredient.price - view.coins;
    return Container(
      decoration: const BoxDecoration(
        color: GameConfig.panel,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(color: GameConfig.panelBorder, width: 2),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0x55FFFFFF),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 14),
              Image.asset(
                KitchenArt.ingredient(ingredient.id),
                width: 120,
                height: 120,
              ),
              const SizedBox(height: 8),
              Text(
                ingredient.name,
                style: const TextStyle(
                  color: GameConfig.textLight,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'For ${recipe.name}',
                style: const TextStyle(
                  color: GameConfig.textMuted,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 18),
              if (missing <= 0)
                CandyButton(
                  label: 'Buy',
                  height: 58,
                  fontSize: 22,
                  icon: const CoinIcon(size: 26),
                  subtitle: '${ingredient.price} coins',
                  onPressed: _busy ? null : _buy,
                )
              else ...[
                Text(
                  'You need $missing more coins.',
                  style: const TextStyle(
                    color: GameConfig.brandAccent,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                CandyButton(
                  label: 'Play a level',
                  subtitle: 'Earn coins',
                  height: 58,
                  fontSize: 22,
                  icon: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                  onPressed: _playLevel,
                ),
              ],
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(
                  'Not now',
                  style: TextStyle(
                    color: GameConfig.textMuted,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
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
