import 'dart:io';

import '../monitoring/error_reporter.dart';
import '../storage/save_lock.dart';
import '../storage/save_service.dart';
import 'kitchen_journal.dart';

/// The two saved values a kitchen change touches. Production uses
/// [SaveService]; tests swap in stores that fail or lag.
abstract class KitchenStore {
  /// Current coin balance.
  int get coins;

  /// Current kitchen JSON, or null.
  String? get kitchenRaw;

  /// Writes coins; false when the phone refused the write.
  Future<bool> writeCoins(int value);

  /// Writes the kitchen JSON; false when the phone refused the write.
  Future<bool> writeKitchen(String json);

  /// Re-reads both values from storage.
  Future<void> reload();
}

/// [KitchenStore] backed by the game's [SaveService].
class SaveServiceKitchenStore implements KitchenStore {
  /// Creates the store.
  const SaveServiceKitchenStore();

  SaveService get _s => SaveService.instance;

  @override
  int get coins => _s.coins;

  @override
  String? get kitchenRaw => _s.kitchenStateRaw;

  @override
  Future<bool> writeCoins(int value) => _s.writeCoinsChecked(value);

  @override
  Future<bool> writeKitchen(String json) => _s.writeKitchenChecked(json);

  @override
  Future<void> reload() => _s.reloadFromDisk();
}

/// Thrown when a kitchen change could not be saved. The coins and kitchen
/// are then either unchanged, or will be completed from the recovery file.
class KitchenSaveException implements Exception {
  /// Creates the error.
  const KitchenSaveException(this.message);

  /// What went wrong.
  final String message;

  @override
  String toString() => 'KitchenSaveException: $message';
}

/// Writes the coin balance and the kitchen together, safely.
///
/// Every change follows the same steps, inside the shared [SaveLock]:
///   1. write the final values to the recovery file ([KitchenJournal]);
///   2. write the coins, then the kitchen;
///   3. re-read both from storage and check them;
///   4. delete the recovery file.
/// A crash or failed write after step 1 leaves the file in place, and
/// [recover] finishes the job on the next launch. A failure in step 1 means
/// nothing was written at all.
class KitchenTransactions {
  /// Creates the writer.
  KitchenTransactions({required this.journal, required this.store});

  /// The recovery file.
  final KitchenJournal journal;

  /// Where coins and kitchen live.
  final KitchenStore store;

  static KitchenTransactions? _instance;

  /// The app's writer. Throws if [configure] has not run.
  static KitchenTransactions get instance {
    final i = _instance;
    if (i == null) throw StateError('KitchenTransactions.configure() first');
    return i;
  }

  /// Whether [configure] has run.
  static bool get isConfigured => _instance != null;

  /// Sets the app's writer (at launch, or in tests).
  static void configure(KitchenTransactions value) => _instance = value;

  /// Sets up the app's writer with the recovery file in [supportDir].
  static void configureForApp(Directory supportDir) => configure(
    KitchenTransactions(
      journal: KitchenJournal(Directory('${supportDir.path}/kitchen')),
      store: const SaveServiceKitchenStore(),
    ),
  );

  /// Saves [coins] and [kitchen] together. Must be called inside
  /// [SaveLock.run] (it takes the lock itself when it isn't held).
  Future<void> commit({
    required String op,
    required int coins,
    required String kitchen,
  }) => SaveLock.run(() async {
    final entry = KitchenJournalEntry(op: op, coins: coins, kitchen: kitchen);
    try {
      await journal.write(entry);
    } catch (e) {
      // Nothing was written: the change simply didn't happen.
      throw KitchenSaveException('recovery file: $e');
    }
    await _apply(entry);
    await journal.clear();
  });

  /// Records the final values of a cloud merge before the merge writes
  /// them (so a crash mid-merge is finished at the next launch).
  Future<void> beginMerge({required int coins, required String kitchen}) =>
      journal.write(
        KitchenJournalEntry(op: 'merge', coins: coins, kitchen: kitchen),
      );

  /// Confirms a cloud merge landed, then deletes its recovery file. If the
  /// values don't match, writes them again from the file.
  Future<void> endMerge() async {
    final entry = await journal.read();
    if (entry == null) return;
    await _apply(entry);
    await journal.clear();
  }

  /// Finishes an interrupted change. Returns true when nothing is pending
  /// any more (including when there was nothing to do).
  Future<bool> recover() => SaveLock.run(() async {
    try {
      final entry = await journal.read();
      if (entry == null) return true;
      await _apply(entry);
      await journal.clear();
      ErrorReporter.log('kitchen recovery applied (${entry.op})');
      return true;
    } catch (e, st) {
      ErrorReporter.recordNonFatal(e, st, reason: 'kitchen_recovery_failed');
      return false;
    }
  });

  Future<void> _apply(KitchenJournalEntry entry) async {
    final okCoins = await store.writeCoins(entry.coins);
    final okKitchen = await store.writeKitchen(entry.kitchen);
    await store.reload();
    if (!okCoins ||
        !okKitchen ||
        store.coins != entry.coins ||
        store.kitchenRaw != entry.kitchen) {
      throw const KitchenSaveException('values did not land in storage');
    }
  }
}
