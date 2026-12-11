import 'dart:async';

import 'package:masala_sort/core/kitchen/kitchen_transactions.dart';

/// In-memory [KitchenStore] with a separate "memory" and "disk", so tests
/// can make writes fail, lag, or crash between the coins and the kitchen.
class FakeKitchenStore implements KitchenStore {
  FakeKitchenStore({int coins = 0, String? kitchen})
    : _diskCoins = coins,
      _memCoins = coins,
      _diskKitchen = kitchen,
      _memKitchen = kitchen;

  int _diskCoins, _memCoins;
  String? _diskKitchen, _memKitchen;

  /// Coins write is refused (returns false, disk unchanged).
  bool failCoins = false;

  /// Kitchen write is refused (returns false, disk unchanged).
  bool failKitchen = false;

  /// Simulates the app being killed right after the coins were written.
  bool crashAfterCoins = false;

  /// Extra delay for every write.
  Duration delay = Duration.zero;

  int writes = 0;

  int get diskCoins => _diskCoins;
  String? get diskKitchen => _diskKitchen;

  @override
  int get coins => _memCoins;

  @override
  String? get kitchenRaw => _memKitchen;

  /// Used by tests that model a wallet change made through the same lock.
  void setCoinsDirect(int v) {
    _memCoins = v;
    _diskCoins = v;
  }

  @override
  Future<bool> writeCoins(int value) async {
    writes++;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    _memCoins = value;
    if (failCoins) return false;
    _diskCoins = value;
    if (crashAfterCoins) throw const SimulatedCrash();
    return true;
  }

  @override
  Future<bool> writeKitchen(String json) async {
    writes++;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    _memKitchen = json;
    if (failKitchen) return false;
    _diskKitchen = json;
    return true;
  }

  @override
  Future<void> reload() async {
    _memCoins = _diskCoins;
    _memKitchen = _diskKitchen;
  }

  /// What a fresh launch would see after a crash.
  FakeKitchenStore relaunch() =>
      FakeKitchenStore(coins: _diskCoins, kitchen: _diskKitchen);
}

/// Thrown by [FakeKitchenStore] to stand in for the app being killed.
class SimulatedCrash implements Exception {
  const SimulatedCrash();
}
