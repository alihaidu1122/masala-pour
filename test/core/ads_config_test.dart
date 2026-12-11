import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/config/ads_config.dart';
import 'package:masala_sort/core/ads/ad_service.dart';

void main() {
  group('RewardedPlacement.kindFor', () {
    test('free coins use coins inventory', () {
      expect(
        RewardedPlacement.kindFor(RewardedPlacement.freeCoins),
        RewardedAdKind.coins,
      );
    });

    test('helpers use hint inventory', () {
      expect(
        RewardedPlacement.kindFor(RewardedPlacement.undo),
        RewardedAdKind.hint,
      );
      expect(
        RewardedPlacement.kindFor(RewardedPlacement.extraJar),
        RewardedAdKind.hint,
      );
      expect(
        RewardedPlacement.kindFor(RewardedPlacement.skip),
        RewardedAdKind.hint,
      );
    });
  });

  group('AdsConfig', () {
    test('production unit IDs are set', () {
      expect(AdsConfig.androidAppId, 'ca-app-pub-3057737353829307~4829420651');
      expect(
        AdsConfig.releaseRewardedCoinsAdUnitId,
        'ca-app-pub-3057737353829307/3054525745',
      );
      expect(
        AdsConfig.releaseRewardedHintAdUnitId,
        'ca-app-pub-3057737353829307/8134240846',
      );
      expect(
        AdsConfig.testRewardedAdUnitId,
        'ca-app-pub-3940256099942544/5224354917',
      );
    });

    test('debug/test builds resolve to the official test rewarded unit', () {
      // flutter_test runs with kReleaseMode == false.
      expect(
        AdsConfig.rewardedAdUnitIdFor(RewardedAdKind.coins),
        AdsConfig.testRewardedAdUnitId,
      );
      expect(
        AdsConfig.rewardedAdUnitIdFor(RewardedAdKind.hint),
        AdsConfig.testRewardedAdUnitId,
      );
    });

    test('interstitials stay off until a real unit id is set', () {
      expect(
        AdsConfig.interstitialsEnabled,
        !AdsConfig.releaseInterstitialAdUnitId.contains('XXXX'),
      );
      expect(AdsConfig.interstitialEveryNLevels, 2);
    });

    test('interstitial frequency defaults remain positive', () {
      expect(AdsConfig.freeUndosPerLevel, greaterThan(0));
      expect(AdsConfig.interstitialEveryNLevels, greaterThan(0));
    });
  });
}
