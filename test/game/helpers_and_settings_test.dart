import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/cloud/account_service.dart';
import 'package:masala_sort/core/settings/settings_model.dart';
import 'package:masala_sort/game/controller/game_controller.dart';
import 'package:masala_sort/game/levels/adaptive_difficulty.dart';
import 'package:masala_sort/game/levels/level.dart';
import 'package:masala_sort/game/logic/rules.dart';
import 'package:masala_sort/ui/widgets/dialogs.dart';

void main() {
  group('hint', () {
    const level = Level(
      id: 30,
      capacity: 4,
      jars: [
        [0, 0, 1, 1],
        [1, 1, 0, 0],
        [],
        [],
      ],
      par: 4,
    );

    test('following hints from the start always wins', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final ctrl = c.read(gameControllerProvider.notifier);
      ctrl.loadLevelData(level);
      const rules = Rules();
      for (var i = 0; i < 20; i++) {
        final s = c.read(gameControllerProvider);
        if (rules.isWon(s.board!)) break;
        final m = ctrl.hintMove();
        expect(m, isNotNull, reason: 'step $i');
        ctrl.applyAnimationComplete(m!.from, m.to);
      }
      expect(c.read(gameControllerProvider).phase, GamePhase.won);
      expect(ctrl.hintMove(), isNull, reason: 'no hint once won');
    });
  });

  test('Mystery layers off removes hidden layers but keeps the rest', () {
    const level = Level(
      id: 40,
      capacity: 4,
      jars: [
        [0, 0, 1, 1],
        [1, 1, 0, 0],
        [],
      ],
      par: 4,
      hidden: [2, 2, 0],
    );
    const t = LevelTuning(
      level: level,
      tier: SkillTier.steady,
      freeUndos: 2,
      pourLimit: 9,
    );
    final plain = t.withoutHidden();
    expect(plain.level.hasHidden, isFalse);
    expect(plain.level.jars, level.jars);
    expect(plain.pourLimit, 9);
    expect(const SettingsModel().mysteryLayers, isTrue);
    expect(
      const SettingsModel().copyWith(mysteryLayers: false).mysteryLayers,
      isFalse,
    );
  });

  test('multiplier bar values', () {
    expect(MultiplierBar.valueAt(0), 2);
    expect(MultiplierBar.valueAt(0.5), 4);
    expect(MultiplierBar.valueAt(0.99), 2);
    expect(MultiplierBar.valueAt(1), 2);
  });

  test('save-progress reminders and sign-in error mapping', () {
    expect(
      [
        for (var l = 1; l <= 200; l++)
          if (AccountService.isReminderLevel(l)) l,
      ],
      [10, 25, 50, 100, 150, 200],
    );
    expect(
      AccountService.resultFor('web-context-canceled'),
      AccountResult.cancelled,
    );
    expect(
      AccountService.resultFor('operation-not-allowed'),
      AccountResult.notConfigured,
    );
    expect(
      AccountService.resultFor('network-request-failed'),
      AccountResult.offline,
    );
    expect(AccountService.resultFor('weird'), AccountResult.failed);
  });
}
