import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/game_config.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/crates/milestone_crates.dart';
import '../../core/storage/save_service.dart';
import '../../game/flame/jar_style.dart';
import '../widgets/game_ui.dart';
import 'crate_dialog.dart';
import 'jar_preview.dart';

/// Every jar style: owned ones can be picked for all levels, the rest show
/// which crate holds them.
class JarCollectionScreen extends ConsumerStatefulWidget {
  /// Creates the jar collection.
  const JarCollectionScreen({super.key});

  @override
  ConsumerState<JarCollectionScreen> createState() =>
      _JarCollectionScreenState();
}

class _JarCollectionScreenState extends ConsumerState<JarCollectionScreen> {
  Future<void> _choose(int index) async {
    await SaveService.instance.setJarChoice(index);
    if (index >= 0) {
      ref
          .read(analyticsServiceProvider)
          .jarChosen(JarStyle.chapters[index].name);
    }
    if (mounted) setState(() {});
  }

  Future<void> _openCrates() async {
    await CrateDialog.showPending(context);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final save = SaveService.instance;
    final owned = MilestoneCrates.ownedJars(save.cratesOpened);
    final choice = save.jarChoice;
    final pending = CrateDialog.pending();
    final next = MilestoneCrates.next(save.levelsCompleted);
    final styles = JarStyle.chapters;

    return GameBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          centerTitle: true,
          title: const OutlinedText('My Jars', fontSize: 26),
        ),
        body: SafeArea(
          top: false,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: pending.isNotEmpty
                      ? CandyButton(
                          label: pending.length == 1
                              ? 'Open your crate!'
                              : 'Open ${pending.length} crates!',
                          height: 56,
                          fontSize: 21,
                          color: CandyColor.orange,
                          onPressed: _openCrates,
                        )
                      : _InfoBar(
                          text: next == null
                              ? 'You own every jar! 🎉'
                              : "Next Moti's crate: level $next "
                                    '(${next - save.levelsCompleted} to go)',
                        ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: _ChapterOption(
                    selected: choice < 0 || !owned.contains(choice),
                    onTap: () => _choose(-1),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 130,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.58,
                  ),
                  itemCount: styles.length,
                  itemBuilder: (context, i) => _JarCard(
                    style: styles[i],
                    owned: owned.contains(i),
                    selected: choice == i && owned.contains(i),
                    crateLevel: MilestoneCrates.crateFor(i),
                    onTap: owned.contains(i) ? () => _choose(i) : null,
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

class _InfoBar extends StatelessWidget {
  const _InfoBar({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: GameConfig.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GameConfig.panelBorder, width: 2),
      ),
      child: Row(
        children: [
          const Text('🎁', style: TextStyle(fontSize: 24)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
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

class _ChapterOption extends StatelessWidget {
  const _ChapterOption({required this.selected, required this.onTap});
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: GameConfig.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? GameConfig.brandAccent : GameConfig.panelBorder,
            width: selected ? 3 : 2,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? GameConfig.brandAccent : Colors.white54,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                "Match each chapter's jar",
                style: TextStyle(
                  color: GameConfig.textLight,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JarCard extends StatelessWidget {
  const _JarCard({
    required this.style,
    required this.owned,
    required this.selected,
    required this.crateLevel,
    required this.onTap,
  });

  final JarStyle style;
  final bool owned;
  final bool selected;
  final int? crateLevel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Widget jar = JarPreview(style: style, width: 46);
    if (!owned) {
      jar = Opacity(
        opacity: 0.35,
        child: ColorFiltered(
          colorFilter: const ColorFilter.mode(
            Color(0xFF120818),
            BlendMode.srcATop,
          ),
          child: jar,
        ),
      );
    }
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
        decoration: BoxDecoration(
          color: owned ? GameConfig.panel : const Color(0x88200A38),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? GameConfig.brandAccent : GameConfig.panelBorder,
            width: selected ? 3 : 1.5,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  jar,
                  if (!owned)
                    const Icon(Icons.lock_rounded, color: Colors.white70),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              owned ? style.name : 'Crate · level $crateLevel',
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(
                color: owned ? GameConfig.textLight : Colors.white60,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
            if (selected)
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Text(
                  'In use',
                  style: TextStyle(
                    color: GameConfig.brandAccent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
