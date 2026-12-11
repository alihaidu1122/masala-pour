import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/kitchen/kitchen_controller.dart';
import 'package:masala_sort/core/kitchen/kitchen_journal.dart';
import 'package:masala_sort/core/kitchen/kitchen_transactions.dart';
import 'package:masala_sort/core/storage/save_service.dart';
import 'package:masala_sort/ui/kitchen/kitchen_cook_dialog.dart';
import 'package:masala_sort/ui/kitchen/kitchen_intro_dialog.dart';
import 'package:masala_sort/ui/kitchen/kitchen_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// First visit shows Moti and Dadi's intro once; cooking plays all four
/// scenes and only then marks the celebration as seen.
void main() {
  late Directory tmp;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'current_level': 40,
      'coins': 300,
      'setting_sound_on': false,
      'setting_music_on': false,
    });
    await SaveService.init();
    tmp = Directory.systemTemp.createTempSync('kitchen_scenes_');
    KitchenTransactions.configure(
      KitchenTransactions(
        journal: KitchenJournal(Directory('${tmp.path}/kitchen')),
        store: const SaveServiceKitchenStore(),
      ),
    );
  });

  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  /// Lets real file writes (the recovery file) finish, then redraws.
  Future<void> settleIo(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<ProviderContainer> pumpKitchen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(393, 852) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: KitchenScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    return container;
  }

  testWidgets('first visit introduces Moti and Dadi, once', (tester) async {
    final c = await pumpKitchen(tester);
    expect(find.text("Meow! I'm Moti 🐾"), findsOneWidget);

    await tester.tap(find.text('Hello, Moti!'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Assalam-o-alaikum, beta!'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      await tester.tap(find.text("Let's cook!"));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settleIo(tester);

    expect(find.text("Meow! I'm Moti 🐾"), findsNothing);
    expect(
      c.read(kitchenProvider).state.seen,
      contains(KitchenIntroDialog.seenKey),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('cooking plays all four scenes, then marks them seen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final recipe = c.read(kitchenProvider).catalog.recipes.first;
    await tester.runAsync(() async {
      for (final ing in recipe.ingredients) {
        await c.read(kitchenProvider.notifier).buy(ing.id);
      }
      await c.read(kitchenProvider.notifier).cook(recipe.id);
    });
    late WidgetRef widgetRef;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          home: Consumer(
            builder: (context, r, _) {
              widgetRef = r;
              return const Scaffold();
            },
          ),
        ),
      ),
    );
    final scaffoldCtx = tester.element(find.byType(Scaffold));
    KitchenCookDialog.show(scaffoldCtx, widgetRef, recipe);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Dadi is cooking…'), findsOneWidget);

    // Under test the cooking scene finishes at once and moves on by itself.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('${recipe.name} is ready!'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("Moti's treat"), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('A gift for Moti!'), findsOneWidget);
    expect(
      c.read(kitchenProvider).state.seen,
      isNot(contains(KitchenCookDialog.seenKey(recipe.id))),
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Lovely!'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settleIo(tester);

    expect(find.text('A gift for Moti!'), findsNothing);
    expect(
      c.read(kitchenProvider).state.seen,
      contains(KitchenCookDialog.seenKey(recipe.id)),
    );
    expect(tester.takeException(), isNull);
  });
}
