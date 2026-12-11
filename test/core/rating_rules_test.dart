import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/cloud/account_service.dart';
import 'package:masala_sort/core/rating/rating_service.dart';
import 'package:masala_sort/ui/widgets/dialogs.dart';

void main() {
  group('RatingService schedule', () {
    test('asks after 15, 40, 75, then every 100', () {
      final levels = [
        for (var l = 1; l <= 300; l++)
          if (RatingService.isAskLevel(l)) l,
      ];
      expect(levels, [15, 40, 75, 175, 275]);
    });

    test('never on a save-progress reminder level', () {
      for (var l = 1; l <= 1000; l++) {
        expect(
          RatingService.isAskLevel(l) && AccountService.isReminderLevel(l),
          isFalse,
          reason: 'level $l',
        );
      }
    });

    test('only happy, unrated players, once per level, at most 4 times', () {
      bool ask({
        int level = 15,
        int stars = 3,
        bool rated = false,
        Set<int> asked = const {},
      }) => RatingService.shouldAsk(
        level: level,
        stars: stars,
        rated: rated,
        asked: asked,
      );
      expect(ask(), isTrue);
      expect(ask(stars: 2), isTrue);
      expect(ask(stars: 1), isFalse);
      expect(ask(rated: true), isFalse);
      expect(ask(asked: {15}), isFalse);
      expect(ask(level: 16), isFalse);
      expect(ask(level: 275, asked: {15, 40, 75, 175}), isFalse);
    });
  });

  testWidgets('rate card shows and returns the choice', (tester) async {
    await tester.binding.setSurfaceSize(const Size(375, 667));
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                result = await GameDialogs.showRateUs(context),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Enjoying it?'), findsOneWidget);
    await tester.tap(find.text('Rate us'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
    await tester.binding.setSurfaceSize(null);
  });
}
