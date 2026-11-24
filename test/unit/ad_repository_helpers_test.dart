import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/ad_constants.dart';
import 'package:memoria_flutter/data/repositories/ad_repository_impl.dart'
    as facade;
import 'package:memoria_flutter/data/repositories/admob/ad_repository_context.dart';
import 'package:memoria_flutter/data/repositories/admob/ad_repository_ids.dart';
import 'package:memoria_flutter/data/repositories/admob/ad_retry_policy.dart';
import 'package:memoria_flutter/domain/entities/ad_native.dart';

void main() {
  group('AdMob yaprak yardımcıları', () {
    test('retry gecikmeleri ve deneme sınırı sabit', () {
      expect(AdRetryPolicy.maxAttempts, 3);
      expect(AdRetryPolicy.delay(0), const Duration(seconds: 5));
      expect(AdRetryPolicy.delay(1), const Duration(seconds: 15));
      expect(AdRetryPolicy.delay(2), const Duration(seconds: 30));
      expect(AdRetryPolicy.delay(9), const Duration(seconds: 30));
    });

    test('üretim ve test birim ID seçimi korunur', () {
      const AdMobAdIds production = AdMobAdIds(useTestIds: false);
      expect(production.interstitialId, AdConstants.interstitialId);
      expect(production.rewardedId, AdConstants.rewardedId);
      expect(
        production.nativeId(AdNativePlacement.homeNative),
        AdConstants.homeNativeId,
      );
      expect(
        production.nativeId(AdNativePlacement.feedNative),
        AdConstants.feedNativeId,
      );

      const AdMobAdIds testIds = AdMobAdIds(useTestIds: true);
      expect(testIds.interstitialId, AdConstants.testInterstitialId);
      expect(testIds.rewardedId, AdConstants.testRewardedId);
      expect(
        testIds.nativeId(AdNativePlacement.homeNative),
        AdConstants.testNativeId,
      );
      expect(
        testIds.nativeId(AdNativePlacement.feedNative),
        AdConstants.testNativeId,
      );
    });

    test('native fabrika kimliği eski import yolundan görünür', () {
      expect(facade.kMemoriaNativeAdFactory, 'memoria_native_ad');
    });
  });

  group('AdRepositoryContext', () {
    test(
      'nesil guard, onay bayrağı ve olay akışı dispose sonrası kapanır',
      () async {
        final AdRepositoryContext context = AdRepositoryContext(
          useTestIds: false,
        );
        final List<AdNativeEvent> events = <AdNativeEvent>[];
        final subscription = context.nativeEventStream.listen(events.add);

        expect(context.canRequestAds, isFalse);
        context.consentChecked = true;
        expect(context.canRequestAds, isTrue);

        expect(context.isCurrentConsent(1), isFalse);
        context.consentGeneration = 1;
        expect(context.isCurrentConsent(1), isTrue);
        expect(context.isCurrentGeneration(2, 2), isTrue);

        context.emitNativeEvent(
          const AdNativeEvent(
            placement: AdNativePlacement.homeNative,
            status: AdNativeStatus.failed,
            slotId: 'slot-1',
            error: 'consent withdrawn',
          ),
        );
        await Future<void>.value();
        expect(events, hasLength(1));
        expect(events.single.error, 'consent withdrawn');

        context.markDisposed();
        expect(context.isCurrentConsent(1), isFalse);
        expect(context.isCurrentGeneration(2, 2), isFalse);
        context.closeNativeEvents();
        expect(() {
          context.emitNativeEvent(
            const AdNativeEvent(
              placement: AdNativePlacement.feedNative,
              status: AdNativeStatus.ready,
            ),
          );
        }, returnsNormally);
        await subscription.cancel();
      },
    );
  });
}
