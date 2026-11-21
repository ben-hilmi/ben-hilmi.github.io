import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/ad_constants.dart';
import 'package:memoria_flutter/domain/entities/ad_native.dart';

void main() {
  test('varsayılan reklam IDleri üretimdir', () {
    expect(AdConstants.useTestIds, isFalse);
    expect(AdConstants.interstitialUnitId, AdConstants.interstitialId);
    expect(AdConstants.rewardedUnitId, AdConstants.rewardedId);
    expect(AdConstants.homeNativeUnitId, AdConstants.homeNativeId);
    expect(AdConstants.feedNativeUnitId, AdConstants.feedNativeId);
    expect(
      AdConstants.unitIdFor(AdNativePlacement.homeNative),
      AdConstants.homeNativeId,
    );
    expect(
      AdConstants.unitIdFor(AdNativePlacement.feedNative),
      AdConstants.feedNativeId,
    );
  });

  test('gerçek SKU → tema eşlemesi korunur', () {
    expect(AdConstants.sageSku, 'theme_adacayi');
    expect(AdConstants.blossomSku, 'theme_sakura');
    expect(AdConstants.premiumSkus, <String>{
      AdConstants.sageSku,
      AdConstants.blossomSku,
    });
    expect(AdConstants.skuForThemeId('sage'), AdConstants.sageSku);
    expect(AdConstants.skuForThemeId('blossom'), AdConstants.blossomSku);
    expect(AdConstants.skuForThemeId('unknown'), isNull);
  });
}
