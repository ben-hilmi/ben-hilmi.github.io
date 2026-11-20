/// Kalıcı premium tema satın alımları sözleşmesi (PRD v3 §12.3).
abstract interface class IapRepository {
  Future<void> initialize();

  /// Satın alınan SKU'lar (örn. `theme_adacayi`, `theme_sakura`).
  Set<String> get purchasedSkus;
  Stream<Set<String>> get purchased;

  bool isPurchased(String sku);

  /// Satın alma isteğini başlatır; sonuç [purchased] stream'inden gelir.
  Future<bool> buy(String sku);

  /// Cihaz değiştiren kullanıcı için zorunlu restore akışı.
  Future<void> restore();

  void dispose();
}
