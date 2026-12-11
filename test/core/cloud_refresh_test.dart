import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/core/cloud/cloud_save_service.dart';
import 'package:masala_sort/core/rewards/wallet_provider.dart';
import 'package:masala_sort/core/storage/progress_provider.dart';
import 'package:masala_sort/core/storage/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('coins and level refresh when a cloud save is merged in late', () async {
    SharedPreferences.setMockInitialValues({});
    await SaveService.init();
    final c = ProviderContainer();
    addTearDown(c.dispose);

    // Screens have already read the empty save.
    expect(c.read(walletProvider).coins, 0);
    expect(c.read(progressProvider).currentLevel, 1);

    // The backup arrives after the start-up wait and is merged in.
    await SaveService.instance.importSnapshot({
      'coins': 250,
      'current_level': 31,
    });
    expect(c.read(walletProvider).coins, 0, reason: 'not refreshed yet');

    CloudSaveService.instance.mergeCount.value++;
    expect(c.read(walletProvider).coins, 250);
    expect(c.read(progressProvider).currentLevel, 31);
  });
}
