import '../../domain/entities/ad_native.dart';

/// PRD v3 §12 — reklam ve satın alma sabitleri.
///
/// Reklam ID'leri deneysel Kotlin projesindeki `AdManager.kt`'den alınmıştır;
/// yayın öncesi Play Console / AdMob panelinden tekrar doğrulanmalıdır.
abstract final class AdConstants {
  // AdMob App ID'si Dart'ta okunmaz; AndroidManifest.xml / Info.plist içinde
  // tutulur. Burada yalnızca reklam birimi ID'leri bulunur.
  static const String interstitialId = 'ca-app-pub-6545380642869030/8612431220';

  /// Yayınlanan AAB `index-C9dYWbyD.js` içindeki gerçek AdMob ID'leri.
  static const String rewardedId = 'ca-app-pub-6545380642869030/5714813254';
  static const String homeNativeId = 'ca-app-pub-6545380642869030/9169034615';
  static const String feedNativeId = 'ca-app-pub-6545380642869030/8100661842';

  static const String testInterstitialId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String testRewardedId = 'ca-app-pub-3940256099942544/5224354917';
  static const String testNativeId = 'ca-app-pub-3940256099942544/2247696110';

  /// Varsayılan üretim ID'leridir. Test ID'leri yalnızca geliştirmede
  /// `--dart-define=MEMORIA_AD_TEST=true` ile açılır.
  static const bool useTestIds = bool.fromEnvironment(
    'MEMORIA_AD_TEST',
    defaultValue: false,
  );

  /// A23 — UMP'yi çocuklara yönelik uygulama olarak işaretler. COPPA/yaş
  /// sınıflandırması yasal etkisi olduğu için varsayılan `false`; yalnızca
  /// `--dart-define=MEMORIA_UNDER_AGE=true` ile değiştirilir.
  static const bool tagForUnderAgeOfConsent = bool.fromEnvironment(
    'MEMORIA_UNDER_AGE',
    defaultValue: false,
  );

  static String get interstitialUnitId =>
      useTestIds ? testInterstitialId : interstitialId;
  static String get rewardedUnitId => useTestIds ? testRewardedId : rewardedId;
  static String get nativeUnitId => feedNativeUnitId;

  static String get homeNativeUnitId =>
      useTestIds ? testNativeId : homeNativeId;

  static String get feedNativeUnitId =>
      useTestIds ? testNativeId : feedNativeId;

  static String unitIdFor(AdNativePlacement placement) =>
      placement == AdNativePlacement.homeNative
      ? homeNativeUnitId
      : feedNativeUnitId;

  /// 3. farklı tarihte ilk reklam, sonra her 5 yeni tarihte bir.
  static const int firstAdAtDistinctDays = 3;
  static const int adInterval = 5;
  static const int dailyCap = 12;

  /// Gerçek Play Store SKU'ları yayınlanan AAB'nin `Gi` sözlüğünden doğrulandı.
  /// `forest` → `theme_adacayi` (görsel tema: `sage`), `blossom` → `theme_sakura`.
  static const String sageSku = 'theme_adacayi';
  static const String blossomSku = 'theme_sakura';
  static const Set<String> premiumSkus = <String>{sageSku, blossomSku};

  static const Map<String, String> skuToThemeId = <String, String>{
    sageSku: 'sage',
    blossomSku: 'blossom',
  };

  static String? themeIdForSku(String sku) => skuToThemeId[sku];

  static String? skuForThemeId(String themeId) {
    for (final MapEntry<String, String> entry in skuToThemeId.entries) {
      if (entry.value == themeId) return entry.key;
    }
    return null;
  }
}
