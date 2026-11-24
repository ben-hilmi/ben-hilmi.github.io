import '../../../core/constants/ad_constants.dart';
import '../../../domain/entities/ad_native.dart';

/// Android native reklam fabrikası kimliği (`MainActivity.kt`).
const String kMemoriaNativeAdFactory = 'memoria_native_ad';

/// AdMob birim ID'lerini test/üretim seçimiyle tek noktada tutar.
class AdMobAdIds {
  const AdMobAdIds({required this.useTestIds});

  final bool useTestIds;

  String get interstitialId =>
      useTestIds ? AdConstants.testInterstitialId : AdConstants.interstitialId;

  String get rewardedId =>
      useTestIds ? AdConstants.testRewardedId : AdConstants.rewardedId;

  String nativeId(AdNativePlacement placement) =>
      useTestIds ? AdConstants.testNativeId : AdConstants.unitIdFor(placement);
}
