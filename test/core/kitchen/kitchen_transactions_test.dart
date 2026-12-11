import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/cloud/save_merge.dart';
import 'package:masala_sort/core/kitchen/kitchen_journal.dart';
import 'package:masala_sort/core/kitchen/kitchen_state.dart';
import 'package:masala_sort/core/kitchen/kitchen_transactions.dart';
import 'package:masala_sort/core/storage/save_lock.dart';

import 'kitchen_test_utils.dart';

const _entry = KitchenJournalEntry(
  op: 'purchase',
  coins: 75,
  kitchen: '{"k":1}',
);

String _kitchenWithAtta() => KitchenState(
  purchases: {
    'a': const KitchenPurchase(
      id: 'a',
      ingredient: 'atta',
      recipe: 'aloo_paratha',
      price: 25,
      timeMs: 1,
    ),
  },
  settled: {
    'atta': const KitchenSettlement(purchaseId: 'a', paid: 25, shortfall: 0),
  },
).encode();

void main() {
  late Directory tmp;
  late KitchenJournal journal;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('kitchen_journal_');
    journal = KitchenJournal(Directory('${tmp.path}/kitchen'));
  });

  tearDown(() async {
    await SaveLock.idle();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  group('KitchenJournal file', () {
    test('write, read back, clear', () async {
      await journal.write(_entry);
      final e = await journal.read();
      expect(e!.coins, 75);
      expect(e.kitchen, '{"k":1}');
      await journal.clear();
      expect(await journal.read(), isNull);
    });

    test('a leftover temporary file is never used, and is deleted', () async {
      await journal.dir.create(recursive: true);
      final tmpFile = File('${journal.dir.path}/journal.json.tmp');
      await tmpFile.writeAsString('{"half written');
      expect(await journal.read(), isNull);
      expect(await tmpFile.exists(), isFalse);
    });

    test('cut-off, wrong checksum and wrong version are moved aside', () async {
      await journal.write(_entry);
      final f = File('${journal.dir.path}/journal.json');
      final good = await f.readAsString();
      final outer = jsonDecode(good) as Map<String, dynamic>;

      final bad = <String>[
        good.substring(0, good.length ~/ 2), // cut off
        jsonEncode({'body': outer['body'], 'sum': '00'}), // wrong checksum
        () {
          final body = jsonEncode({
            'v': 99,
            'op': 'x',
            'coins': 1,
            'kitchen': '',
          });
          // Correct checksum, but a format this app doesn't know.
          return jsonEncode({
            'body': body,
            'sum': sha256.convert(utf8.encode(body)).toString(),
          });
        }(),
        '',
      ];
      for (final text in bad) {
        await f.writeAsString(text);
        expect(await journal.read(), isNull, reason: text);
        expect(await f.exists(), isFalse);
        expect(await journal.hasBadFile(), isTrue);
      }
    });

    test('a write that cannot happen throws and leaves no journal', () async {
      // Put a plain file where the folder should be.
      await File(journal.dir.path).create(recursive: true);
      await expectLater(journal.write(_entry), throwsA(anything));
    });
  });

  group('KitchenTransactions', () {
    test(
      'commit writes coins and kitchen together, then clears the file',
      () async {
        final store = FakeKitchenStore(coins: 100);
        final tx = KitchenTransactions(journal: journal, store: store);
        await tx.commit(op: 'purchase', coins: 75, kitchen: _kitchenWithAtta());
        expect(store.diskCoins, 75);
        expect(store.diskKitchen, _kitchenWithAtta());
        expect(await journal.read(), isNull);
      },
    );

    test('recovery file cannot be written: nothing changes', () async {
      await File(journal.dir.path).create(recursive: true);
      final store = FakeKitchenStore(coins: 100);
      final tx = KitchenTransactions(journal: journal, store: store);
      await expectLater(
        tx.commit(op: 'purchase', coins: 75, kitchen: _kitchenWithAtta()),
        throwsA(isA<KitchenSaveException>()),
      );
      expect(store.diskCoins, 100);
      expect(store.writes, 0);
    });

    test('crash after the coins, before the kitchen: next launch finishes '
        'it once, and only once', () async {
      final store = FakeKitchenStore(coins: 100)..crashAfterCoins = true;
      final tx = KitchenTransactions(journal: journal, store: store);
      await expectLater(
        tx.commit(op: 'purchase', coins: 75, kitchen: _kitchenWithAtta()),
        throwsA(isA<SimulatedCrash>()),
      );
      expect(store.diskCoins, 75);
      expect(store.diskKitchen, isNull); // the two disagree on disk

      // Relaunch (fresh memory) and recover, several times.
      final after = store.relaunch();
      final tx2 = KitchenTransactions(journal: journal, store: after);
      for (var i = 0; i < 3; i++) {
        expect(await tx2.recover(), isTrue);
        expect(after.diskCoins, 75);
        expect(after.diskKitchen, _kitchenWithAtta());
      }
      expect(await journal.read(), isNull);
    });

    test('crash right after the recovery file: next launch completes the '
        'purchase', () async {
      await journal.write(
        KitchenJournalEntry(
          op: 'purchase',
          coins: 75,
          kitchen: _kitchenWithAtta(),
        ),
      );
      final store = FakeKitchenStore(coins: 100);
      final tx = KitchenTransactions(journal: journal, store: store);
      expect(await tx.recover(), isTrue);
      expect(store.diskCoins, 75);
      expect(KitchenState.decode(store.diskKitchen).owns('atta'), isTrue);
    });

    test('a refused write keeps the file; recovery fails until storage '
        'works, then succeeds', () async {
      final store = FakeKitchenStore(coins: 100)..failKitchen = true;
      final tx = KitchenTransactions(journal: journal, store: store);
      await expectLater(
        tx.commit(op: 'purchase', coins: 75, kitchen: _kitchenWithAtta()),
        throwsA(isA<KitchenSaveException>()),
      );
      expect(await tx.recover(), isFalse);
      expect(await journal.read(), isNotNull);

      store.failKitchen = false;
      expect(await tx.recover(), isTrue);
      expect(store.diskCoins, 75);
      expect(store.diskKitchen, _kitchenWithAtta());
    });

    test('refused coins write is caught by the read-back check', () async {
      final store = FakeKitchenStore(coins: 100)..failCoins = true;
      final tx = KitchenTransactions(journal: journal, store: store);
      await expectLater(
        tx.commit(op: 'purchase', coins: 75, kitchen: _kitchenWithAtta()),
        throwsA(isA<KitchenSaveException>()),
      );
      expect(store.coins, 100, reason: 'memory re-read from disk');
    });

    test('slow writes never lose coins added at the same time', () async {
      final rnd = Random(7);
      for (var run = 0; run < 100; run++) {
        final store = FakeKitchenStore(coins: 500)
          ..delay = Duration(microseconds: rnd.nextInt(300));
        final tx = KitchenTransactions(journal: journal, store: store);
        var expected = 500;
        final work = <Future<void>>[];
        for (var i = 0; i < 6; i++) {
          if (rnd.nextBool()) {
            // A kitchen purchase of 25, decided inside the lock.
            expected -= 25;
            work.add(
              SaveLock.run(
                () => tx.commit(
                  op: 'purchase',
                  coins: store.coins - 25,
                  kitchen: '{}',
                ),
              ),
            );
          } else {
            // A level reward of 10, like WalletNotifier.add.
            expected += 10;
            work.add(
              SaveLock.run(() async {
                final c = store.coins;
                await Future<void>.delayed(
                  Duration(microseconds: rnd.nextInt(300)),
                );
                store.setCoinsDirect(c + 10);
              }),
            );
          }
        }
        await Future.wait(work);
        expect(store.diskCoins, expected, reason: 'run $run');
      }
    });

    test('interrupted cloud merge is finished at the next launch and a '
        'repeat merge does not charge again', () async {
      // Local: phone B, ahead, no kitchen. Cloud: phone A with Atta.
      final local = <String, Object>{'current_level': 30, 'coins': 900};
      final cloud = <String, Object>{
        'current_level': 20,
        'coins': 475,
        KitchenState.saveKey: _kitchenWithAtta(),
      };
      final merged = SaveMerge.merge(local, cloud);
      expect(merged['coins'], 875);

      // The merge records its final values, writes the coins, then the app
      // is killed before the kitchen is written.
      final store = FakeKitchenStore(coins: 900)..crashAfterCoins = true;
      final tx = KitchenTransactions(journal: journal, store: store);
      await tx.beginMerge(
        coins: merged['coins']! as int,
        kitchen: merged[KitchenState.saveKey]! as String,
      );
      await expectLater(store.writeCoins(875), throwsA(isA<SimulatedCrash>()));

      // Next launch: recovery runs first.
      final after = store.relaunch();
      expect(
        await KitchenTransactions(journal: journal, store: after).recover(),
        isTrue,
      );
      expect(after.diskCoins, 875);

      // Then the cloud merge runs again with the same cloud copy.
      final relaunched = <String, Object>{
        'current_level': 30,
        'coins': after.diskCoins,
        KitchenState.saveKey: after.diskKitchen!,
      };
      for (var i = 0; i < 3; i++) {
        final again = SaveMerge.merge(relaunched, cloud);
        expect(again['coins'], 875);
      }
    });
  });
}
