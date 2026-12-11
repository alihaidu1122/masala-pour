import 'dart:async';

/// One shared queue for every change to the coin balance and kitchen save.
///
/// Wallet methods, kitchen purchases, launch recovery and the cloud merge
/// all run inside [run], one at a time, so a slow write can never let one
/// of them overwrite a balance another has just changed. Nested calls from
/// inside a locked section run straight away instead of waiting on
/// themselves.
abstract final class SaveLock {
  static Future<void> _tail = Future<void>.value();
  static final Object _zoneKey = Object();

  /// Whether the current code is already running inside the lock.
  static bool get isHeld => Zone.current[_zoneKey] == true;

  /// Runs [body] after every earlier locked section has finished.
  static Future<T> run<T>(Future<T> Function() body) {
    if (isHeld) return body();
    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;
    return previous
        .then((_) {
          return runZoned(body, zoneValues: {_zoneKey: true});
        })
        .whenComplete(done.complete);
  }

  /// Waits for every section queued so far (for tests).
  static Future<void> idle() => _tail;
}
