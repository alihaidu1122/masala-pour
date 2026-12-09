import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/app.dart';
import 'package:masala_sort/config/game_config.dart';
import 'package:masala_sort/core/storage/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _initSave() async {
  SharedPreferences.setMockInitialValues({});
  await SaveService.init();
}

void main() {
  testWidgets('Splash shows brand then navigates to Home', (tester) async {
    await _initSave();
    await tester.pumpWidget(const ProviderScope(child: MasalaSortApp()));

    expect(find.bySemanticsLabel(GameConfig.appName), findsOneWidget);

    await tester.pump(GameConfig.splashDuration);
    await tester.pumpAndSettle();

    expect(find.text('Play'), findsOneWidget);
    expect(find.text('Map'), findsWidgets);
    expect(find.text('Spice Book'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('Home can open the map, Spice Book and Settings', (tester) async {
    await _initSave();
    await tester.pumpWidget(const ProviderScope(child: MasalaSortApp()));
    await tester.pump(GameConfig.splashDuration);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Map').last);
    await tester.pumpAndSettle();
    expect(find.text('Spice Route'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Spice Book'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 10 spices found'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Color-blind mode'), findsOneWidget);
    expect(find.text('Fast animations'), findsOneWidget);
    expect(find.text('Sound effects'), findsOneWidget);
  });

  testWidgets('Settings screen toggles persist to SaveService', (tester) async {
    await _initSave();
    await tester.pumpWidget(const ProviderScope(child: MasalaSortApp()));
    await tester.pump(GameConfig.splashDuration);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    // Toggle color-blind mode
    final colorBlindSwitch = find.widgetWithText(
      SwitchListTile,
      'Color-blind mode',
    );
    expect(colorBlindSwitch, findsOneWidget);
    await tester.tap(colorBlindSwitch);
    await tester.pumpAndSettle();

    expect(SaveService.instance.loadSettings().colorBlindMode, isTrue);

    // Scroll down to reveal Privacy policy and options
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();

    // Privacy policy opens the hosted page in the browser.
    expect(find.text('Privacy policy'), findsOneWidget);

    // Privacy options opens UMP form when required (no local OK dialog).
    expect(find.text('Privacy options'), findsOneWidget);
  });

  testWidgets('Back on Home asks before quitting', (tester) async {
    await _initSave();
    await tester.pumpWidget(const ProviderScope(child: MasalaSortApp()));
    await tester.pump(GameConfig.splashDuration);
    await tester.pumpAndSettle();

    // Android system back.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Quit game?'), findsOneWidget);

    await tester.tap(find.text('Keep playing'));
    await tester.pumpAndSettle();
    expect(find.text('Quit game?'), findsNothing);
    expect(find.text('Play'), findsOneWidget);
  });

  testWidgets('Home Play shows Continue for a saved attempt', (tester) async {
    await _initSave();
    await SaveService.instance.saveGameJson({'v': 1, 'key': 'level:1'});
    // Malformed snapshot: label stays plain.
    await tester.pumpWidget(const ProviderScope(child: MasalaSortApp()));
    await tester.pump(GameConfig.splashDuration);
    await tester.pumpAndSettle();
    expect(find.text('Continue level 1'), findsNothing);

    await SaveService.instance.saveGameJson({
      'v': 1,
      'key': 'level:1',
      'history': [
        [
          {
            'c': 4,
            'l': [0, 0],
          },
          {
            'c': 4,
            'l': [0, 0],
          },
          {'c': 4, 'l': []},
        ],
      ],
      'moves': 1,
      'undos': 3,
      'extraJar': false,
      'hidden': [0, 0, 0],
    });
    await tester.pumpAndSettle();
    expect(find.text('Continue level 1'), findsOneWidget);

    await SaveService.instance.clearSavedGame();
    await tester.pumpAndSettle();
    expect(find.text('Continue level 1'), findsNothing);
  });

  test('GameConfig exposes 10 distinct spices', () {
    expect(GameConfig.spices, hasLength(10));
    final ids = GameConfig.spices.map((s) => s.id).toSet();
    final symbols = GameConfig.spices.map((s) => s.symbol).toSet();
    final colors = GameConfig.spices.map((s) => s.color.toARGB32()).toSet();
    expect(ids, hasLength(10));
    expect(symbols, hasLength(10));
    expect(colors, hasLength(10));
  });
}
