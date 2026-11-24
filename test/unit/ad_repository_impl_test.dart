import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/data/repositories/ad_repository_impl.dart';
import 'package:memoria_flutter/domain/entities/ad_native.dart';

import '../helpers/fake_ad_repository.dart';

void main() {
  test('onay yoksa gösterim ve önbellek erişimi kapalıdır', () async {
    final AdMobAdRepository ads = AdMobAdRepository();
    addTearDown(ads.dispose);

    expect(ads.canRequestAds, isFalse);
    expect(ads.isInterstitialReady, isFalse);
    expect(ads.isRewardedReady, isFalse);
    expect(ads.isNativeReady(AdNativePlacement.homeNative), isFalse);
    expect(await ads.showInterstitial(), isFalse);
    expect(await ads.showRewarded(), isFalse);
    expect(ads.acquireNativeView(AdNativePlacement.homeNative, 'slot'), isNull);
  });

  test('dispose sonrası gösterim ve önbellek erişimi reddedilir', () async {
    final AdMobAdRepository ads = AdMobAdRepository();
    ads.dispose();
    addTearDown(ads.dispose);

    expect(await ads.showInterstitial(), isFalse);
    expect(await ads.showRewarded(), isFalse);
    expect(ads.acquireNativeView(AdNativePlacement.feedNative, 'slot'), isNull);
  });

  test('fake repository onay kapalıyken cached reklamı göstermez', () async {
    final FakeAdRepository ads = FakeAdRepository(consent: false);
    addTearDown(ads.dispose);

    expect(await ads.showInterstitial(), isFalse);
    expect(await ads.showRewarded(), isFalse);
    expect(ads.interstitialShows, 0);
    expect(ads.rewardedShows, 0);
  });
}
