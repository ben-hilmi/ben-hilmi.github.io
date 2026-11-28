/// Mağaza sorgusu zaman aşımına uğradığında üretilen kararlı hata kodu.
const String iapStoreUnavailable = 'IAP_STORE_UNAVAILABLE';

/// Kalıcı premium tema satın alımları sözleşmesi (PRD v3 §12.3).
abstract interface class IapRepository {
  Future<void> initialize();

  /// Satın alınan SKU'lar (örn. `theme_adacayi`, `theme_sakura`).
  Set<String> get purchasedSkus;
  Stream<Set<String>> get purchased;

  /// Mağazadan gelen yerelleştirilmiş fiyatlar (SKU → fiyat).
  ///
  /// Mağaza bağlantısı yoksa boş kalır; UI fiyatı gizler, satın alma
  /// akışını engellemez.
  Map<String, String> get productPrices;

  /// Kalıcılık/doğrulama ve mağaza hataları için gözlemlenebilir kanal.
  Stream<String> get errors;

  /// Son gözlemlenen hata kodu (test/diagnostic).
  String? get lastError;

  bool isPurchased(String sku);

  /// Satın alma isteğini başlatır; sonuç [purchased] stream'inden gelir.
  Future<bool> buy(String sku);

  /// Cihaz değiştiren kullanıcı için zorunlu restore akışı.
  Future<void> restore();

  void dispose();
}
