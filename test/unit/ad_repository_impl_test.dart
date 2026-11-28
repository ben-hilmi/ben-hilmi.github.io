import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/data/repositories/ad_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/admob/ad_repository_context.dart';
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

  test('UMP under-age bayrağı yapılandırılabilir (varsayılan false)', () {
    final AdMobAdRepository ads = AdMobAdRepository(
      tagForUnderAgeOfConsent: true,
    );
    addTearDown(ads.dispose);
    expect(ads.tagForUnderAgeOfConsent, isTrue);
    final AdMobAdRepository defaults = AdMobAdRepository();
    addTearDown(defaults.dispose);
    expect(defaults.tagForUnderAgeOfConsent, isFalse);
  });

  test('dispose sonrası gösterim ve önbellek erişimi reddedilir', () async {
    final AdMobAdRepository ads = AdMobAdRepository();
    ads.dispose();
    addTearDown(ads.dispose);

    expect(await ads.showInterstitial(), isFalse);
    expect(await ads.showRewarded(), isFalse);
    expect(ads.acquireNativeView(AdNativePlacement.feedNative, 'slot'), isNull);
  });

  test('UMP onayı SDK başlatmadan önce tamamlanır', () async {
    final AdRepositoryContext context = AdRepositoryContext(useTestIds: true);
    final List<String> order = <String>[];
    final AdMobAdRepository ads = AdMobAdRepository(
      context: context,
      sdkInitializer: () async {
        order.add('sdk');
      },
      consentRequester: () async {
        order.add('consent:start');
        await Future<void>.delayed(Duration.zero);
        context.consentChecked = true;
        order.add('consent:end');
      },
    );
    addTearDown(ads.dispose);

    await ads.initialize();

    expect(order, <String>['consent:start', 'consent:end', 'sdk']);
  });

  test(
    'onay yoksa SDK başlamaz, sonraki onayda yalnızca bir kez başlar',
    () async {
      final AdRepositoryContext context = AdRepositoryContext(useTestIds: true);
      int sdkCalls = 0;
      final AdMobAdRepository ads = AdMobAdRepository(
        context: context,
        sdkInitializer: () async {
          sdkCalls++;
        },
        consentRequester: () async {
          context.consentChecked = false;
        },
      );
      addTearDown(ads.dispose);

      await ads.initialize();
      expect(sdkCalls, 0);

      // Gizlilik formuyla sonradan onay gelirse aynı yol kullanılır ve guard
      // ikinci çağrıda yeniden init yapmaz.
      context.consentChecked = true;
      await ads.startSdkIfAllowed();
      await ads.startSdkIfAllowed();
      expect(sdkCalls, 1);
    },
  );

  test('fake repository onay kapalıyken cached reklamı göstermez', () async {
    final FakeAdRepository ads = FakeAdRepository(consent: false);
    addTearDown(ads.dispose);

    expect(await ads.showInterstitial(), isFalse);
    expect(await ads.showRewarded(), isFalse);
    expect(ads.interstitialShows, 0);
    expect(ads.rewardedShows, 0);
  });
}
