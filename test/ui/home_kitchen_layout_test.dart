import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/app.dart';
import 'package:masala_sort/config/game_config.dart';
import 'package:masala_sort/core/kitchen/kitchen_journal.dart';
import 'package:masala_sort/core/kitchen/kitchen_transactions.dart';
import 'package:masala_sort/core/storage/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The home screen must fit, with the kitchen card showing, on small and
/// large phones alike (a layout overflow fails the test).
void main() {
  late Directory tmp;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'current_level': 40, 'coins': 300});
    await SaveService.init();
    tmp = Directory.systemTemp.createTempSync('home_kitchen_');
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

  for (final size in const [
    Size(360, 640), // small Android
    Size(375, 667), // iPhone SE
    Size(393, 852), // iPhone 15
    Size(430, 932), // large iPhone
  ]) {
    testWidgets('home fits at ${size.width.toInt()}x${size.height.toInt()}', (
      tester,
    ) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const ProviderScope(child: MasalaSortApp()));
      await tester.pump(GameConfig.splashDuration);
      await tester.pumpAndSettle();

      expect(find.text('Play'), findsOneWidget);
      expect(
        find.textContaining("Dadi's Kitchen", findRichText: true),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
