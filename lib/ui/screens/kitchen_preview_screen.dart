import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/game_config.dart';
import '../../core/rewards/wallet_provider.dart';
import '../widgets/coin_widgets.dart';

/// Art prototype for Dadi's Kitchen: the generated background and Moti,
/// shown at real phone size next to the game's own UI.
///
/// Development only. It is reached solely when the app is built with
/// `--dart-define=MASALA_KITCHEN_PREVIEW=true` (see [GameConfig]). Nothing
/// here saves data or touches the wallet beyond reading the balance.
class KitchenPreviewScreen extends ConsumerStatefulWidget {
  /// Creates the preview.
  const KitchenPreviewScreen({super.key});

  @override
  ConsumerState<KitchenPreviewScreen> createState() =>
      _KitchenPreviewScreenState();
}

class _KitchenPreviewScreenState extends ConsumerState<KitchenPreviewScreen>
    with TickerProviderStateMixin {
  static const _bg = 'assets/kitchen/kitchen_bg.jpg';
  static const _idle = 'assets/kitchen/moti_idle.png';
  static const _happyAsset = 'assets/kitchen/moti_happy.png';

  /// Size of the background picture, used to place Moti on its floor.
  static const _bgSize = Size(756, 1344);

  /// Where Moti's paws rest, as a fraction of the background picture.
  static const _motiFeet = Offset(0.27, 0.80);

  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  bool _happy = false;
  Timer? _back;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage(_happyAsset), context);
  }

  @override
  void dispose() {
    _back?.cancel();
    _breath.dispose();
    _hop.dispose();
    super.dispose();
  }

  void _pet() {
    setState(() => _happy = true);
    _hop.forward(from: 0);
    _back?.cancel();
    _back = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _happy = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final coins = ref.watch(walletProvider).coins;
    return Scaffold(
      backgroundColor: GameConfig.bgDeep,
      body: LayoutBuilder(
        builder: (context, box) {
          // Same maths as BoxFit.cover, so Moti stays on the painted floor.
          final scale = [
            box.maxWidth / _bgSize.width,
            box.maxHeight / _bgSize.height,
          ].reduce((a, b) => a > b ? a : b);
          final dx = (box.maxWidth - _bgSize.width * scale) / 2;
          final dy = (box.maxHeight - _bgSize.height * scale) / 2;
          final feet = Offset(
            dx + _motiFeet.dx * _bgSize.width * scale,
            dy + _motiFeet.dy * _bgSize.height * scale,
          );
          final motiW = box.maxWidth * 0.36;
          final motiH = motiW * 780 / 664;
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(_bg, fit: BoxFit.cover),
              // Soft evening warmth and a darker top for the HUD.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x99000000),
                      Color(0x00000000),
                      Color(0x00000000),
                      Color(0x66200840),
                    ],
                    stops: [0, 0.16, 0.7, 1],
                  ),
                ),
              ),
              Positioned(
                left: feet.dx - motiW / 2,
                top: feet.dy - motiH,
                width: motiW,
                height: motiH,
                child: GestureDetector(
                  onTap: _pet,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_breath, _hop]),
                    builder: (context, child) {
                      final b = Curves.easeInOut.transform(_breath.value);
                      final h = _hop.isAnimating
                          ? -14 * (1 - (2 * _hop.value - 1).abs())
                          : 0.0;
                      return Transform.translate(
                        offset: Offset(0, h),
                        child: Transform(
                          alignment: Alignment.bottomCenter,
                          transform: Matrix4.diagonal3Values(
                            1 + 0.006 * b,
                            1 + 0.018 * b,
                            1,
                          ),
                          child: child,
                        ),
                      );
                    },
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Contact shadow so he sits on the floor.
                        Positioned(
                          left: motiW * 0.14,
                          right: motiW * 0.14,
                          bottom: -motiH * 0.015,
                          height: motiH * 0.07,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(100),
                              gradient: const RadialGradient(
                                colors: [Color(0x55301808), Color(0x00301808)],
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 160),
                            child: Image.asset(
                              _happy ? _happyAsset : _idle,
                              key: ValueKey(_happy),
                              fit: BoxFit.contain,
                              alignment: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 12, 0),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Back',
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: GameConfig.textLight,
                            ),
                          ),
                          const Expanded(
                            child: Text(
                              "Dadi's Kitchen",
                              style: TextStyle(
                                color: GameConfig.textLight,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                shadows: [
                                  Shadow(blurRadius: 6, color: Colors.black54),
                                ],
                              ),
                            ),
                          ),
                          CoinPill(amount: coins),
                        ],
                      ),
                    ),
                    const Spacer(),
                    const _RecipeCardMock(),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Placeholder recipe card, only to judge how text and slots read over the
/// painted kitchen. Not the final design.
class _RecipeCardMock extends StatelessWidget {
  const _RecipeCardMock();

  @override
  Widget build(BuildContext context) {
    Widget slot(String label, bool owned) => Expanded(
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: owned ? const Color(0xFFFFF1C2) : const Color(0x33FFFFFF),
              border: Border.all(
                color: owned ? GameConfig.brandAccent : const Color(0x88FFFFFF),
                width: 2,
              ),
            ),
            child: Icon(
              owned ? Icons.check_rounded : Icons.add_rounded,
              color: owned ? const Color(0xFF7A3B00) : Colors.white70,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: GameConfig.textLight,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: const Color(0xE62A0D4D),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GameConfig.panelBorder, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'Aloo Paratha',
                  style: TextStyle(
                    color: GameConfig.textLight,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '2 / 4',
                style: TextStyle(
                  color: GameConfig.brandAccent,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              slot('Atta', true),
              slot('Aloo', true),
              slot('Mirch', false),
              slot('Ghee', false),
            ],
          ),
        ],
      ),
    );
  }
}
