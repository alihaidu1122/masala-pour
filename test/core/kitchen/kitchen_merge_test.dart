import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/cloud/save_merge.dart';
import 'package:masala_sort/core/kitchen/kitchen_catalog.dart';
import 'package:masala_sort/core/kitchen/kitchen_merge.dart';
import 'package:masala_sort/core/kitchen/kitchen_state.dart';

KitchenPurchase _p(String id, String ing, int price, int t) => KitchenPurchase(
  id: id,
  ingredient: ing,
  recipe: 'aloo_paratha',
  price: price,
  timeMs: t,
);

/// A kitchen where [purchases] were bought and paid in this balance.
KitchenState _bought(List<KitchenPurchase> purchases) => KitchenState(
  purchases: {for (final p in purchases) p.id: p},
  settled: {
    for (final p in purchases)
      p.ingredient: KitchenSettlement(
        purchaseId: p.id,
        paid: p.price,
        shortfall: 0,
      ),
  },
);

Map<String, Object> _save({
  required int level,
  required int coins,
  KitchenState? kitchen,
}) => {
  'current_level': level,
  'coins': coins,
  if (kitchen != null) KitchenState.saveKey: kitchen.encode(),
};

KitchenState _kitchenOf(Map<String, Object> save) =>
    KitchenState.decode(save[KitchenState.saveKey]);

void main() {
  group('KitchenCatalog', () {
    test('first-release recipe totals', () {
      final r = KitchenCatalog.defaults.recipes;
      expect([for (final x in r) x.totalPrice], [120, 240, 450]);
      expect(r.last.ingredients, hasLength(5));
    });

    test('Remote Config prices: valid ones apply, bad ones are ignored', () {
      final c = KitchenCatalog.fromRemote(
        enabled: true,
        pricesJson:
            '{"atta": 20, "aloo": -5, "ghee": "x", "nope": 9, '
            '"masala": 99999}',
      );
      expect(c.priceOf('atta'), 20);
      expect(c.priceOf('aloo'), 30);
      expect(c.priceOf('ghee'), 35);
      expect(c.priceOf('masala'), 120);
      expect(
        KitchenCatalog.fromRemote(
          enabled: true,
          pricesJson: '{oops',
        ).priceOf('atta'),
        25,
      );
    });

    test('Remote switch and unlock level', () {
      final off = KitchenCatalog.fromRemote(enabled: false, unlockLevel: 0);
      expect(off.enabled, isFalse);
      expect(off.unlockLevel, KitchenCatalog.defaultUnlockLevel);
    });
  });

  group('KitchenState', () {
    test('encode/decode round trip, stable text', () {
      final s = _bought([_p('b', 'aloo', 30, 2), _p('a', 'atta', 25, 1)])
          .copyWith(cooked: {'aloo_paratha'}, seen: {'cook:aloo_paratha'});
      final again = KitchenState.decode(s.encode());
      expect(again.encode(), s.encode());
      expect(again.ownedIngredients, {'atta', 'aloo'});
    });

    test('damaged data keeps what it can', () {
      expect(KitchenState.decode('not json').purchases, isEmpty);
      expect(KitchenState.decode(null).purchases, isEmpty);
      final s = KitchenState.decode(
        '{"purchases":{"a":{"i":"atta","r":"x","p":25,"t":1},'
        '"bad":{"i":3}},"settled":{"atta":{"id":"a","p":-1,"s":0}}}',
      );
      expect(s.purchases.keys, ['a']);
      expect(s.settled, isEmpty);
    });

    test('main purchase: earliest, then smallest id', () {
      final s = KitchenState(
        purchases: {
          'z': _p('z', 'atta', 30, 5),
          'y': _p('y', 'atta', 25, 5),
          'x': _p('x', 'atta', 40, 9),
        },
      );
      expect(s.mainPurchase('atta')!.id, 'y');
    });
  });

  group('KitchenMerge', () {
    test("winner's own settlements are never charged again", () {
      final k = _bought([_p('a', 'atta', 25, 1)]);
      final (out, coins) = KitchenMerge.merge(
        winner: k,
        loser: KitchenState.empty,
        winnerCoins: 100,
      );
      expect(coins, 100);
      expect(out.settled['atta']!.purchaseId, 'a');
    });

    test("an ingredient bought only on the loser is charged once", () {
      final (out, coins) = KitchenMerge.merge(
        winner: KitchenState.empty,
        loser: _bought([_p('a', 'atta', 25, 1)]),
        winnerCoins: 100,
      );
      expect(coins, 75);
      expect(out.owns('atta'), isTrue);
      expect(out.settled['atta']!.paid, 25);
    });

    test('balance never goes below zero; the gap is a shortfall', () {
      final (out, coins) = KitchenMerge.merge(
        winner: KitchenState.empty,
        loser: _bought([_p('a', 'atta', 25, 1)]),
        winnerCoins: 10,
      );
      expect(coins, 0);
      expect(out.settled['atta']!.paid, 10);
      expect(out.settled['atta']!.shortfall, 15);
      // Merging the result again charges nothing more.
      final (_, again) = KitchenMerge.merge(
        winner: out,
        loser: _bought([_p('a', 'atta', 25, 1)]),
        winnerCoins: coins,
      );
      expect(again, 0);
    });

    test('same ingredient bought on two phones: one ingredient, both '
        'records kept, main record decides the price', () {
      final a = _bought([_p('id-A', 'atta', 25, 1000)]); // earlier, 25
      final b = _bought([_p('id-B', 'atta', 30, 2000)]); // later, 30
      // Neither side's settlement is on the winner: winner has none.
      final loser = KitchenState(purchases: {...a.purchases, ...b.purchases});
      for (var i = 0; i < 20; i++) {
        final shuffled = KitchenState(
          purchases: Map.fromEntries(
            (loser.purchases.entries.toList()..shuffle()),
          ),
        );
        final (out, coins) = KitchenMerge.merge(
          winner: KitchenState.empty,
          loser: shuffled,
          winnerCoins: 100,
        );
        expect(coins, 75, reason: 'earliest record (25) is the price');
        expect(out.purchases.keys.toSet(), {'id-A', 'id-B'});
        expect(out.ownedIngredients, {'atta'});
        expect(out.settled['atta']!.purchaseId, 'id-A');
      }
    });

    test('two phones each paid for the same ingredient: winner keeps its '
        'own payment, nothing more is charged', () {
      final (out, coins) = KitchenMerge.merge(
        winner: _bought([_p('id-B', 'atta', 30, 2000)]),
        loser: _bought([_p('id-A', 'atta', 25, 1000)]),
        winnerCoins: 470,
      );
      expect(coins, 470);
      expect(out.purchases, hasLength(2));
      expect(out.settled['atta']!.purchaseId, 'id-B');
    });

    test('cooked recipes and seen celebrations are combined', () {
      final (out, _) = KitchenMerge.merge(
        winner: const KitchenState(cooked: {'kheer'}, seen: {'a'}),
        loser: const KitchenState(cooked: {'aloo_paratha'}, seen: {'b'}),
        winnerCoins: 0,
      );
      expect(out.cooked, {'kheer', 'aloo_paratha'});
      expect(out.seen, {'a', 'b'});
    });
  });

  group('SaveMerge with the kitchen (two phones)', () {
    // Phone A spent 120 offline on Atta+Aloo+Mirch+Ghee... here: one 25-coin
    // Atta from 500 → 475. Phone B is further ahead and richer.
    final phoneA = _save(
      level: 20,
      coins: 475,
      kitchen: _bought([_p('A1', 'atta', 25, 1000)]),
    );
    final phoneB = _save(level: 30, coins: 900);

    test('A is the local save, B the cloud: B wins, Atta charged once', () {
      final m = SaveMerge.merge(phoneA, phoneB);
      expect(m['current_level'], 30);
      expect(m['coins'], 875);
      expect(_kitchenOf(m).owns('atta'), isTrue);
    });

    test('reverse order gives the same result', () {
      final m = SaveMerge.merge(phoneB, phoneA);
      expect(m['coins'], 875);
      expect(_kitchenOf(m).owns('atta'), isTrue);
    });

    test('repeating the merge never charges twice', () {
      var local = SaveMerge.merge(phoneA, phoneB);
      for (var i = 0; i < 5; i++) {
        local = SaveMerge.merge(local, phoneB); // cloud not yet updated
        expect(local['coins'], 875);
        local = SaveMerge.merge(local, phoneA); // an older phone signs in
        expect(local['coins'], 875);
        local = SaveMerge.merge(phoneA, local); // other way round
        expect(local['coins'], 875);
      }
    });

    test('older phone signing in later still never double-charges', () {
      final merged = SaveMerge.merge(phoneB, phoneA); // B uploads 875 + Atta
      final oldPhone = _save(level: 5, coins: 50);
      final m = SaveMerge.merge(oldPhone, merged);
      expect(m['coins'], 875);
      expect(m['current_level'], 30);
    });

    test('no kitchen on either side: coins untouched', () {
      final m = SaveMerge.merge(
        _save(level: 3, coins: 10),
        _save(level: 4, coins: 99),
      );
      expect(m['coins'], 99);
      expect(m.containsKey(KitchenState.saveKey), isFalse);
    });
  });
}
