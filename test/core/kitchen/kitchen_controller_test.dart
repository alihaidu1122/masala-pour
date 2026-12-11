import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/kitchen/kitchen_catalog.dart';
import 'package:masala_sort/core/kitchen/kitchen_controller.dart';
import 'package:masala_sort/core/kitchen/kitchen_journal.dart';
import 'package:masala_sort/core/kitchen/kitchen_state.dart';
import 'package:masala_sort/core/kitchen/kitchen_transactions.dart';
import 'package:masala_sort/core/remote_config/remote_config_service.dart';
import 'package:masala_sort/core/rewards/wallet_provider.dart';
import 'package:masala_sort/core/storage/save_lock.dart';
import 'package:masala_sort/core/storage/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory tmp;
  late ProviderContainer c;
  late RemoteConfigService rc;

  Future<void> setUpSave({int level = 6, int coins = 500}) async {
    SharedPreferences.setMockInitialValues({
      'current_level': level,
      'coins': coins,
    });
    await SaveService.init();
    tmp = await Directory.systemTemp.createTemp('kitchen_ctrl_');
    KitchenTransactions.configure(
      KitchenTransactions(
        journal: KitchenJournal(Directory('${tmp.path}/kitchen')),
        store: const SaveServiceKitchenStore(),
      ),
    );
    rc = RemoteConfigService();
    c = ProviderContainer(
      overrides: [remoteConfigProvider.overrideWithValue(rc)],
    );
  }

  KitchenController kitchen() => c.read(kitchenProvider.notifier);
  KitchenView view() => c.read(kitchenProvider);
  KitchenState saved() =>
      KitchenState.decode(SaveService.instance.kitchenStateRaw);

  tearDown(() async {
    await SaveLock.idle();
    c.dispose();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('locked until level 5 is finished', () async {
    await setUpSave(level: 5);
    expect(view().visible, isFalse);
    expect(await kitchen().buy('atta'), KitchenBuyResult.notAvailable);
    expect(SaveService.instance.coins, 500);

    await SaveService.instance.advanceLevel(6);
    c.invalidate(kitchenProvider);
    expect(view().visible, isTrue);
  });

  test('buying takes the price once and saves the purchase', () async {
    await setUpSave();
    expect(await kitchen().buy('atta'), KitchenBuyResult.bought);
    expect(SaveService.instance.coins, 475);
    expect(c.read(walletProvider).coins, 475);
    expect(saved().owns('atta'), isTrue);
    expect(saved().settled['atta']!.paid, 25);
    expect(view().ownedCount(view().currentRecipe!), 1);
  });

  test('a double tap charges once', () async {
    await setUpSave();
    final results = await Future.wait([
      kitchen().buy('atta'),
      kitchen().buy('atta'),
      kitchen().buy('atta'),
    ]);
    expect(results.where((r) => r == KitchenBuyResult.bought), hasLength(1));
    expect(
      results.where((r) => r == KitchenBuyResult.alreadyOwned),
      hasLength(2),
    );
    expect(SaveService.instance.coins, 475);
    expect(saved().purchases, hasLength(1));
  });

  test('not enough coins: nothing changes', () async {
    await setUpSave(coins: 20);
    expect(await kitchen().buy('atta'), KitchenBuyResult.notEnoughCoins);
    expect(SaveService.instance.coins, 20);
    expect(SaveService.instance.kitchenStateRaw, isNull);
  });

  test('recipes open in order; cooking needs every ingredient', () async {
    await setUpSave(coins: 1000);
    expect(await kitchen().buy('chawal'), KitchenBuyResult.notAvailable);
    expect(await kitchen().cook('aloo_paratha'), KitchenCookResult.notReady);

    for (final i in ['atta', 'aloo', 'mirch', 'ghee']) {
      expect(await kitchen().buy(i), KitchenBuyResult.bought);
    }
    expect(SaveService.instance.coins, 880);
    expect(view().readyToCook(view().currentRecipe!), isTrue);
    expect(await kitchen().cook('aloo_paratha'), KitchenCookResult.cooked);
    expect(
      await kitchen().cook('aloo_paratha'),
      KitchenCookResult.alreadyCooked,
    );
    expect(SaveService.instance.coins, 880, reason: 'cooking is free');

    // Purchase records are kept after cooking.
    expect(saved().purchases, hasLength(4));
    expect(view().currentRecipe!.id, 'kheer');
    expect(await kitchen().buy('chawal'), KitchenBuyResult.bought);
  });

  test('celebrations are remembered', () async {
    await setUpSave();
    await kitchen().markSeen('cook:aloo_paratha');
    await kitchen().markSeen('cook:aloo_paratha');
    expect(saved().seen, {'cook:aloo_paratha'});
    expect(SaveService.instance.coins, 500);
  });

  test('switching the kitchen off hides it but keeps the progress', () async {
    await setUpSave();
    await kitchen().buy('atta');
    final before = SaveService.instance.kitchenStateRaw;

    rc.kitchen = KitchenCatalog.fromRemote(enabled: false);
    c.invalidate(kitchenProvider);
    expect(view().visible, isFalse);
    expect(await kitchen().buy('aloo'), KitchenBuyResult.notAvailable);
    expect(SaveService.instance.kitchenStateRaw, before);

    rc.kitchen = KitchenCatalog.fromRemote(enabled: true);
    c.invalidate(kitchenProvider);
    expect(view().visible, isTrue);
    expect(view().state.owns('atta'), isTrue);
  });

  test(
    'a purchase and level rewards at the same time keep every coin',
    () async {
      await setUpSave();
      final wallet = c.read(walletProvider.notifier);
      await Future.wait([
        wallet.add(10),
        kitchen().buy('atta'),
        wallet.add(20),
        wallet.trySpend(30),
        kitchen().buy('aloo'),
        wallet.add(5),
      ]);
      // 500 + 10 + 20 - 30 + 5 - 25 - 30
      expect(SaveService.instance.coins, 450);
      expect(saved().ownedIngredients, {'atta', 'aloo'});
    },
  );

  test('a failed save charges nothing', () async {
    await setUpSave();
    // Make the recovery file impossible to write.
    final blocked = Directory('${tmp.path}/blocked');
    await File(blocked.path).create(recursive: true);
    KitchenTransactions.configure(
      KitchenTransactions(
        journal: KitchenJournal(blocked),
        store: const SaveServiceKitchenStore(),
      ),
    );
    expect(await kitchen().buy('atta'), KitchenBuyResult.saveFailed);
    expect(SaveService.instance.coins, 500);
    expect(SaveService.instance.kitchenStateRaw, isNull);
  });

  test('cloud snapshot includes the kitchen', () async {
    await setUpSave();
    await kitchen().buy('atta');
    final snap = SaveService.instance.exportSnapshot();
    expect(snap[KitchenState.saveKey], isA<String>());
  });
}
