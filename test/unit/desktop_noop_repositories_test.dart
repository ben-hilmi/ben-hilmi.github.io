import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/data/repositories/desktop_noop_repositories.dart';

void main() {
  test('Windows no-op reklam servisi çağrıları güvenle reddeder', () async {
    final NoOpAdRepository ads = const NoOpAdRepository();

    expect(ads.canRequestAds, isFalse);
    expect(ads.isInterstitialReady, isFalse);
    expect(ads.isRewardedReady, isFalse);
    expect(ads.nativeEvents, emitsDone);
    await expectLater(ads.initialize(), completes);
    await expectLater(ads.requestConsentUpdate(), completes);
    await expectLater(ads.loadInterstitial(), completes);
    await expectLater(ads.loadRewarded(), completes);
    expect(await ads.showInterstitial(), isFalse);
    expect(await ads.showRewarded(), isFalse);
    await expectLater(ads.showPrivacyOptionsForm(), completes);
  });

  test('Windows no-op mağaza servisi satın almayı reddeder', () async {
    final NoOpIapRepository iap = const NoOpIapRepository();

    expect(iap.purchasedSkus, isEmpty);
    expect(iap.lastError, isNull);
    expect(iap.isPurchased('theme_adacayi'), isFalse);
    expect(iap.purchased, emitsDone);
    expect(iap.errors, emitsDone);
    await expectLater(iap.initialize(), completes);
    expect(await iap.buy('theme_adacayi'), isFalse);
    await expectLater(iap.restore(), completes);
  });
}
