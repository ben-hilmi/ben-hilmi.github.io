import '../../domain/entities/ad_native.dart';
import '../../domain/repositories/ad_repository.dart';
import '../../domain/repositories/iap_repository.dart';

/// Windows'ta `google_mobile_ads` ve `in_app_purchase` native köprüsü yoktur.
///
/// Bu uygulamalar çağrıları sessizce reddeder: reklam gösterilmez, satın alma
/// yapılamaz, ancak defter/PIN/yedek akışları çalışmaya devam eder. Catch'e
/// güvenmek yerine sözleşmenin tamamını karşılayan no-op sınıflar kullanılır.
class NoOpAdRepository implements AdRepository {
  const NoOpAdRepository();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> requestConsentUpdate() async {}

  @override
  bool get canRequestAds => false;

  @override
  Future<void> loadInterstitial() async {}

  @override
  bool get isInterstitialReady => false;

  @override
  Future<bool> showInterstitial() async => false;

  @override
  Future<void> loadRewarded() async {}

  @override
  bool get isRewardedReady => false;

  @override
  Future<bool> showRewarded() async => false;

  @override
  Future<void> loadNative({
    required AdNativePlacement placement,
    required String slotId,
    required AdNativeStyle style,
  }) async {}

  @override
  bool isNativeReady(AdNativePlacement placement) => false;

  @override
  DateTime? nativeReadyUntil(AdNativePlacement placement) => null;

  @override
  AdNativeView? acquireNativeView(AdNativePlacement placement, String slotId) =>
      null;

  @override
  void releaseNativeView(AdNativePlacement placement, String slotId) {}

  @override
  Stream<AdNativeEvent> get nativeEvents => Stream<AdNativeEvent>.empty();

  @override
  Future<void> showPrivacyOptionsForm() async {}

  @override
  void dispose() {}
}

class NoOpIapRepository implements IapRepository {
  const NoOpIapRepository();

  @override
  Future<void> initialize() async {}

  @override
  Set<String> get purchasedSkus => const <String>{};

  @override
  Stream<Set<String>> get purchased => Stream<Set<String>>.empty();

  @override
  Map<String, String> get productPrices => const <String, String>{};

  @override
  Stream<String> get errors => Stream<String>.empty();

  @override
  String? get lastError => null;

  @override
  bool isPurchased(String sku) => false;

  @override
  Future<bool> buy(String sku) async => false;

  @override
  Future<void> restore() async {}

  @override
  void dispose() {}
}
