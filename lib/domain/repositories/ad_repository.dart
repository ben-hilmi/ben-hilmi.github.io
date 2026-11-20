import '../entities/ad_native.dart';

/// Reklam altyapısı sözleşmesi (PRD v3 §12).
///
/// UMP onayı olmadan `canRequestAds` false döner; kadans motoru reklam
/// istemez. Safe Mode / migrasyon / PIN ekranı açıkken bu repository
/// çağrılmaz (çağrı yapan UI bu durumu bilir).
abstract interface class AdRepository {
  Future<void> initialize();
  Future<void> requestConsentUpdate();

  bool get canRequestAds;

  Future<void> loadInterstitial();
  bool get isInterstitialReady;
  Future<bool> showInterstitial();

  Future<void> loadRewarded();
  bool get isRewardedReady;
  Future<bool> showRewarded();

  /// Vite `AdMob.loadNativeAd` / `positionNativeAd` / `removeNativeAd`
  /// karşılığı. Yuva kimliği [slotId] olaylarda geri verilir.
  Future<void> loadNative({
    required AdNativePlacement placement,
    required String slotId,
    required AdNativeStyle style,
  });

  bool isNativeReady(AdNativePlacement placement);

  DateTime? nativeReadyUntil(AdNativePlacement placement);

  /// Önbellekteki yerel reklamı gösterilebilir Flutter widget'ı olarak döner.
  AdNativeView? acquireNativeView(
    AdNativePlacement placement,
    String slotId,
  );

  /// Görünüm kapatıldığında yuvayı serbest bırakır; önbellek korunur.
  void releaseNativeView(AdNativePlacement placement, String slotId);

  /// `ready` / `failed` / `presented` ve tam kart gesture olayları.
  Stream<AdNativeEvent> get nativeEvents;

  /// UMP "Reklam gizlilik seçenekleri" formu (Vite `showPrivacyOptionsForm`).
  Future<void> showPrivacyOptionsForm();

  void dispose();
}
