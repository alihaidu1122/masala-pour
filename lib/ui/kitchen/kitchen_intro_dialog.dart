import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/game_config.dart';
import '../../core/audio/sound_service.dart';
import '../../core/kitchen/kitchen_controller.dart';
import '../widgets/game_ui.dart';
import 'kitchen_art.dart';

/// First visit to the kitchen: Moti says hello, then Dadi explains how the
/// kitchen works. Shown once; marked seen when the player finishes it.
class KitchenIntroDialog extends ConsumerStatefulWidget {
  const KitchenIntroDialog._();

  /// Seen-key for the intro.
  static const seenKey = 'intro';

  /// Shows the intro if it hasn't been seen yet.
  static Future<void> showIfNew(BuildContext context, WidgetRef ref) async {
    final state = ref.read(kitchenProvider).state;
    // Players who already cooked something know the kitchen.
    if (state.seen.contains(seenKey) || state.cooked.isNotEmpty) return;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xE6120428),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => const KitchenIntroDialog._(),
      transitionBuilder: (_, anim, _, child) =>
          FadeTransition(opacity: anim, child: child),
    );
  }

  @override
  ConsumerState<KitchenIntroDialog> createState() => _KitchenIntroDialogState();
}

class _KitchenIntroDialogState extends ConsumerState<KitchenIntroDialog> {
  int _page = 0;

  static const _pages = [
    (
      KitchenArt.motiCurious,
      'Meow! I\'m Moti 🐾',
      'I live in Dadi\'s kitchen. My corner is a bit bare… '
          'but Dadi says good food makes a happy home!',
      'Hello, Moti!',
    ),
    (
      KitchenArt.dadi,
      'Assalam-o-alaikum, beta!',
      'Bring me the ingredients and I\'ll cook my family\'s favourite '
          'dishes. Win levels to earn coins, then buy what I need.',
      'Next',
    ),
    (
      KitchenArt.dadiLaugh,
      'And Moti gets a treat!',
      'Every dish we cook, Moti gets something special for his corner. '
          'Let\'s start with Aloo Paratha!',
      'Let\'s cook!',
    ),
  ];

  Future<void> _next() async {
    ref.read(soundServiceProvider).playTap();
    if (_page < _pages.length - 1) {
      setState(() => _page++);
      return;
    }
    await ref
        .read(kitchenProvider.notifier)
        .markSeen(KitchenIntroDialog.seenKey);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final (art, title, body, button) = _pages[_page];
    return SafeArea(
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            decoration: BoxDecoration(
              color: GameConfig.panel,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: GameConfig.brandAccent, width: 2.5),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: ScaleTransition(
                  scale: Tween(begin: 0.92, end: 1.0).animate(anim),
                  child: child,
                ),
              ),
              child: Column(
                key: ValueKey(_page),
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 210,
                    child: Image.asset(art, fit: BoxFit.contain),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: GameConfig.brandAccent,
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: GameConfig.textLight,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        Container(
                          width: i == _page ? 18 : 7,
                          height: 7,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: i == _page
                                ? GameConfig.brandAccent
                                : const Color(0x55FFFFFF),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  CandyButton(
                    label: button,
                    height: 54,
                    fontSize: 21,
                    color: _page == _pages.length - 1
                        ? CandyColor.green
                        : CandyColor.orange,
                    onPressed: _next,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
