import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';

import '../../config/game_config.dart';
import '../../core/storage/progress_provider.dart';
import '../../game/levels/spice_book.dart';
import '../widgets/game_ui.dart';
import '../widgets/spice_package.dart';

/// Spice Book: every spice the player has met on the Spice Route, with a
/// short fact, and dark cards for the ones still ahead.
class SpiceBookScreen extends ConsumerWidget {
  /// Creates the Spice Book.
  const SpiceBookScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final level = ref.watch(progressProvider).currentLevel;
    final found = SpiceBook.foundCount(level);
    final total = SpiceBook.entries.length;

    return GameBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          centerTitle: true,
          title: const OutlinedText('Spice Book', fontSize: 26),
          actions: [
            TextButton.icon(
              onPressed: () => Navigator.of(context).pushNamed(AppRoutes.jars),
              icon: const Icon(
                Icons.local_drink_rounded,
                color: Color(0xFFFFD54A),
              ),
              label: const Text(
                'My Jars',
                style: TextStyle(
                  color: Color(0xFFFFD54A),
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                  child: _BookProgress(found: found, total: total),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.9,
                  ),
                  itemCount: total,
                  itemBuilder: (context, i) {
                    final e = SpiceBook.entries[i];
                    return EntranceFade(
                      delay: Duration(milliseconds: 40 * i),
                      child: SpiceBook.isFound(e, level)
                          ? _FoundCard(entry: e)
                          : _MissingCard(entry: e),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookProgress extends StatelessWidget {
  const _BookProgress({required this.found, required this.total});
  final int found;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$found of $total spices found',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : found / total,
            minHeight: 10,
            backgroundColor: const Color(0x33000000),
            valueColor: const AlwaysStoppedAnimation(Color(0xFFFFC83D)),
          ),
        ),
      ],
    );
  }
}

class _FoundCard extends StatelessWidget {
  const _FoundCard({required this.entry});
  final SpiceEntry entry;

  @override
  Widget build(BuildContext context) {
    final color = GameConfig.spiceById(entry.colorId).color;
    return Semantics(
      label: '${entry.name}, from ${entry.origin}. ${entry.fact}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(color, const Color(0xFF2A1240), 0.55)!,
              const Color(0xFF241036),
            ],
          ),
          border: Border.all(color: color.withValues(alpha: 0.8), width: 2),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 14),
          ],
        ),
        child: Column(
          children: [
            SpicePackageIcon(colorId: entry.colorId, size: 64),
            const SizedBox(height: 6),
            FittedBox(
              child: OutlinedText(entry.name, fontSize: 20, color: color),
            ),
            Text(
              entry.origin.toUpperCase(),
              style: const TextStyle(
                color: Color(0xFFE6D3FF),
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Text(
                entry.fact,
                textAlign: TextAlign.center,
                overflow: TextOverflow.fade,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MissingCard extends StatelessWidget {
  const _MissingCard({required this.entry});
  final SpiceEntry entry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Unknown spice. Found on level ${entry.unlockLevel}.',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: const Color(0x55000000),
          border: Border.all(color: const Color(0x33FFFFFF), width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const OutlinedText('?', fontSize: 48, color: Color(0xFF6E5A88)),
            const SizedBox(height: 8),
            Text(
              'Level ${entry.unlockLevel}',
              style: const TextStyle(
                color: Color(0xFFBFA8DC),
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Text(
              'on the Spice Route',
              style: TextStyle(color: Color(0x99FFFFFF), fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
