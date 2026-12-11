import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// The final values a kitchen change will write: the coin balance and the
/// kitchen JSON, together.
class KitchenJournalEntry {
  /// Creates an entry.
  const KitchenJournalEntry({
    required this.op,
    required this.coins,
    required this.kitchen,
  });

  /// What started the change ("purchase", "cook", "merge", ...).
  final String op;

  /// Coin balance to write.
  final int coins;

  /// Kitchen JSON to write.
  final String kitchen;
}

/// Thrown when the recovery file can't be written or checked.
class KitchenJournalException implements Exception {
  /// Creates the error.
  const KitchenJournalException(this.message);

  /// What went wrong.
  final String message;

  @override
  String toString() => 'KitchenJournalException: $message';
}

/// A small crash-recovery file kept apart from the main save.
///
/// Before the coins and the kitchen are written, their final values go into
/// this file. If the app stops between the two writes, the next launch
/// finds the file and writes both values again, so the balance and the
/// kitchen can never disagree. Writing the same values twice is harmless.
///
/// The file is written safely: to a temporary file first, flushed to disk,
/// renamed over the real name (one atomic step on the same folder), then
/// read back and checked. Each file carries a format version and a SHA-256
/// checksum; a cut-off or damaged file is moved aside, never applied. A
/// leftover temporary file is never mistaken for a real one.
class KitchenJournal {
  /// Creates a journal stored in [dir].
  KitchenJournal(this.dir);

  /// Folder holding the journal (created when needed).
  final Directory dir;

  /// Current file format.
  static const int formatVersion = 1;

  File get _file => File('${dir.path}/journal.json');
  File get _tmp => File('${dir.path}/journal.json.tmp');
  File get _bad => File('${dir.path}/journal.bad');

  /// Writes [entry] durably. Throws [KitchenJournalException] (or an I/O
  /// error) if it can't be written and read back exactly; in that case
  /// nothing else should be written.
  Future<void> write(KitchenJournalEntry entry) async {
    await dir.create(recursive: true);
    final body = jsonEncode({
      'v': formatVersion,
      'op': entry.op,
      'coins': entry.coins,
      'kitchen': entry.kitchen,
    });
    final text = jsonEncode({'body': body, 'sum': _sum(body)});
    final raf = await _tmp.open(mode: FileMode.write);
    try {
      await raf.writeString(text);
      await raf.flush();
    } finally {
      await raf.close();
    }
    await _tmp.rename(_file.path);
    final back = await _file.readAsString();
    if (back != text) {
      throw const KitchenJournalException('read-back mismatch');
    }
  }

  /// Reads a pending entry, or null when there is none. Deletes a leftover
  /// temporary file; moves a damaged journal aside to `journal.bad`.
  Future<KitchenJournalEntry?> read() async {
    if (await _tmp.exists()) await _tmp.delete();
    if (!await _file.exists()) return null;
    final entry = _parse(await _file.readAsString());
    if (entry == null) {
      if (await _bad.exists()) await _bad.delete();
      await _file.rename(_bad.path);
    }
    return entry;
  }

  /// Removes the journal once both values are safely written.
  Future<void> clear() async {
    if (await _file.exists()) await _file.delete();
  }

  /// Whether a damaged journal was set aside (for diagnostics).
  Future<bool> hasBadFile() => _bad.exists();

  static KitchenJournalEntry? _parse(String text) {
    try {
      final outer = jsonDecode(text);
      if (outer is! Map) return null;
      final body = outer['body'], sum = outer['sum'];
      if (body is! String || sum is! String || _sum(body) != sum) return null;
      final b = jsonDecode(body);
      if (b is! Map || b['v'] != formatVersion) return null;
      final op = b['op'], coins = b['coins'], kitchen = b['kitchen'];
      if (op is! String || coins is! int || kitchen is! String || coins < 0) {
        return null;
      }
      return KitchenJournalEntry(op: op, coins: coins, kitchen: kitchen);
    } catch (_) {
      return null;
    }
  }

  static String _sum(String body) =>
      sha256.convert(utf8.encode(body)).toString();
}
