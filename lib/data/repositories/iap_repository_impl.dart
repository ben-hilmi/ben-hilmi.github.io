import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../core/constants/ad_constants.dart';
import '../../core/constants/app_constants.dart';
import '../../core/error/app_logger.dart';
import '../../data/datasources/preferences.dart';
import '../../data/datasources/secure_storage.dart';
import '../../domain/repositories/iap_repository.dart';

/// [StoreIapRepository] tarafından kullanılan dar mağaza sözleşmesi.
///
/// `InAppPurchase.instance` ilk erişimde yerel billing bağlantısı açar; bu
/// sözleşme testlerin gerçek plugin'i hiç kurmadan aynı akışı doğrulamasını
/// sağlar. Üretimde [_PluginIapStore] bu sözleşmeyi plugin'e devreder.
abstract interface class IapStore {
  Future<bool> isAvailable();

  Stream<List<PurchaseDetails>> get purchaseStream;

  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers);

  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam});

  Future<void> restorePurchases();

  Future<void> completePurchase(PurchaseDetails purchase);
}

class _PluginIapStore implements IapStore {
  _PluginIapStore(this._iap);

  final InAppPurchase _iap;

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _iap.purchaseStream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) =>
      _iap.queryProductDetails(identifiers);

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) =>
      _iap.buyNonConsumable(purchaseParam: purchaseParam);

  @override
  Future<void> restorePurchases() => _iap.restorePurchases();

  @override
  Future<void> completePurchase(PurchaseDetails purchase) =>
      _iap.completePurchase(purchase);
}

/// Gerçek `in_app_purchase` uygulaması. Non-consumable SKU'lar kalıcıdır;
/// her `purchased` / `restored` olayı temayı anında açar ve tamamlanır.
///
/// GÜVENLİK NOTU (H10): Bu sınıf mağaza faturasını bir backend'de doğrulayamaz.
/// Sunucu doğrulaması olmadan istemci tarafı yetkilendirme tam anlamıyla
/// spoof-proof değildir; gelir lansmanı öncesi Play/App Store token doğrulayan
/// bir backend zorunludur. Bu sürümde yerel olarak en güçlü koruma uygulanır:
///  * yalnızca mağaza stream'inden gelen, doğrulama verisi dolu olaylar kabul
///    edilir;
///  * önbellek, Keystore/Keychain'de tutulan HMAC anahtarıyla imzalanır; düz
///    SharedPreferences düzenlemesiyle SKU eklenemez;
///  * kalıcılık hatası sessizce yutulmaz, [errors] kanalından bildirilir ve
///    işlem tamamlanmadan bırakılır (bir sonraki açılışta tekrar standardize
///    edilir).
class StoreIapRepository implements IapRepository {
  StoreIapRepository({IapStore? store, this.preferences, required this.secure})
    : _store = store ?? _PluginIapStore(InAppPurchase.instance);

  static const String _tag = 'IapRepository';
  static const String _integrityKeyId = 'memoria_iap_integrity_key_v1';
  static const String _cacheVersion = 'v2';
  static const int _persistAttempts = 2;

  final IapStore _store;
  final PreferencesStore? preferences;
  final SecureKeyValueStore secure;
  final Set<String> _purchased = <String>{};
  final Map<String, String> _prices = <String, String>{};
  final StreamController<Set<String>> _controller =
      StreamController<Set<String>>.broadcast();
  final StreamController<String> _errors = StreamController<String>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  bool _restoreAttempted = false;
  Future<void>? _cacheLoad;
  Future<void>? _initialization;
  bool _disposed = false;
  Future<void> _purchaseQueue = Future<void>.value();

  Future<void> loadCachedPurchases() => _cacheLoad ??= _hydratePurchases();

  @override
  Set<String> get purchasedSkus => Set<String>.from(_purchased);

  @override
  Stream<Set<String>> get purchased => _controller.stream;

  @override
  Map<String, String> get productPrices =>
      Map<String, String>.unmodifiable(_prices);

  /// Kalıcılık/doğrulama hataları için gözlemlenebilir kanal.
  @override
  Stream<String> get errors => _errors.stream;

  /// Son gözlemlenen kalıcılık hatasının kararlı kodu (test/diagnostic).
  @override
  String? lastError;

  @override
  bool isPurchased(String sku) => _purchased.contains(sku);

  @override
  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    if (_disposed) return;
    await loadCachedPurchases();
    if (_disposed) return;
    try {
      final bool available = await _store.isAvailable().timeout(
        const Duration(seconds: 3),
        onTimeout: () => false,
      );
      if (!available || _disposed) {
        _report(iapStoreUnavailable);
        return;
      }
    } on Object catch (error, stack) {
      _report(iapStoreUnavailable);
      AppLogger.warn(_tag, error, stack);
      return;
    }
    _subscription = _store.purchaseStream.listen(
      (List<PurchaseDetails> purchases) {
        _purchaseQueue = _purchaseQueue
            .then((_) => _onPurchases(purchases))
            .catchError((Object error, StackTrace stack) {
              AppLogger.warn(_tag, error, stack);
            });
      },
      onError: (Object error, StackTrace stack) {
        AppLogger.warn(_tag, error, stack);
      },
    );
    try {
      final ProductDetailsResponse response = await _store
          .queryProductDetails(AdConstants.premiumSkus)
          .timeout(const Duration(seconds: 10));
      for (final ProductDetails detail in response.productDetails) {
        if (detail.price.isNotEmpty) _prices[detail.id] = detail.price;
      }
      // Fiyatlar UI'da StreamBuilder ile gösterilir; aboneliği yenilemek için
      // mevcut satın alma setini bir kez daha yayınla.
      if (_prices.isNotEmpty && !_disposed) _controller.add(purchasedSkus);
    } on TimeoutException catch (error, stack) {
      // Store bağlantısı yoksa satın alma pasif kalır; veri etkilenmez.
      _report(iapStoreUnavailable);
      AppLogger.warn(_tag, error, stack);
    } on Object catch (error, stack) {
      AppLogger.warn(_tag, error, stack);
    }
    // Kalıcı SKU yoksa yeniden kurulum / cihaz değişimi için tek seferlik
    // restore dene. Kullanıcı "Satın alımları geri yükle"ye basarsa ayrıca
    // restore() çalışır; tamamlama yalnızca purchase stream'inde yapılır.
    if (!_restoreAttempted && !_disposed) {
      unawaited(_tryRestoreOnStartup());
    }
  }

  static Future<String> _getOrCreateIntegrityKeyFrom(
    SecureKeyValueStore secure,
  ) async {
    final String? existing = await secure.read(_integrityKeyId);
    if (existing != null && existing.isNotEmpty) return existing;
    final String created = base64.encode(
      List<int>.generate(32, (int _) => Random.secure().nextInt(256)),
    );
    await secure.write(_integrityKeyId, created);
    return created;
  }

  static Future<String> _macFor(Set<String> skus, String key) async {
    final List<String> sorted = skus.toList()..sort();
    final Mac mac = await Hmac.sha256().calculateMac(
      utf8.encode('$_cacheVersion|${sorted.join(',')}'),
      secretKey: SecretKey(base64.decode(key)),
    );
    return base64.encode(mac.bytes);
  }

  /// İmzalı v2 satın alma önbelleğini yazar (migrasyon ve IAP ortak yardımcısı).
  static Future<void> persistSignedCache(
    PreferencesStore store,
    SecureKeyValueStore secure,
    Set<String> purchased,
  ) async {
    final List<String> skus = purchased.toList()..sort();
    final String key = await _getOrCreateIntegrityKeyFrom(secure);
    final String mac = await _macFor(skus.toSet(), key);
    await store.write(
      AppConstants.prefPurchasedSkus,
      jsonEncode(<String, Object>{
        'v': _cacheVersion,
        'skus': skus,
        'mac': mac,
      }),
    );
  }

  Future<String?> _readIntegrityKey() => secure.read(_integrityKeyId);

  Future<String> _mac(Set<String> skus, String key) => _macFor(skus, key);

  /// Soğuk açılış: önbellekteki non-consumable SKU'ları temaları açmadan önce
  /// yükle. İmzasız/eski format yalnızca anahtar hiç yoksa (ilk yükseltme)
  /// kabul edilir ve hemen imzalı formata çevrilir.
  Future<void> _hydratePurchases() async {
    final PreferencesStore? store = preferences;
    if (store == null) return;
    try {
      final String? raw = await store.read(AppConstants.prefPurchasedSkus);
      if (raw == null || raw.isEmpty) return;
      final Object? decoded = jsonDecode(raw);
      final String? existingKey = await _readIntegrityKey();
      Set<String> restored = <String>{};
      bool needsRewrite = false;

      if (decoded is Map && decoded['v'] == _cacheVersion) {
        final Object? listed = decoded['skus'];
        final String? mac = decoded['mac'] as String?;
        if (existingKey != null &&
            mac != null &&
            listed is List &&
            mac ==
                await _mac(listed.whereType<String>().toSet(), existingKey)) {
          restored = listed
              .whereType<String>()
              .where(AdConstants.premiumSkus.contains)
              .toSet();
        } else {
          _report('IAP_CACHE_INTEGRITY_FAILED');
          // Restore yalnızca initialize() içinde, purchaseStream dinleyicisi
          // kurulduktan sonra yapılır; erken çağrı geri yüklenen olayı kaybeder.
        }
      } else if (decoded is List &&
          (existingKey == null || existingKey.isEmpty)) {
        // v1 düz liste: ilk açılışta imzalı v2'ye yükselt.
        restored = decoded
            .whereType<String>()
            .where(AdConstants.premiumSkus.contains)
            .toSet();
        needsRewrite = true;
      } else {
        _report('IAP_CACHE_FORMAT_INVALID');
        // Restore, initialize() sonrasına ertelenir (yukarıdaki not).
      }

      if (restored.isEmpty) return;
      _purchased.addAll(restored);
      if (!_controller.isClosed) _controller.add(purchasedSkus);
      if (needsRewrite) await _persistPurchases(restored);
    } on Object catch (error, stack) {
      AppLogger.warn(_tag, error, stack);
    }
  }

  void _report(String code) {
    lastError = code;
    if (!_errors.isClosed) _errors.add(code);
    AppLogger.warn(_tag, StateError(code));
  }

  Future<void> _persistPurchases(Set<String> purchased) async {
    final PreferencesStore? store = preferences;
    if (store == null) return;
    await persistSignedCache(store, secure, purchased);
  }

  Future<void> _tryRestoreOnStartup() async {
    if (_restoreAttempted || _disposed) return;
    _restoreAttempted = true;
    try {
      await _store.restorePurchases().timeout(const Duration(seconds: 10));
    } on TimeoutException catch (error, stack) {
      _report(iapStoreUnavailable);
      AppLogger.warn(_tag, error, stack);
    } on Object catch (error, stack) {
      // Kullanıcıya hata mesajı gösterilmez; bir sonraki açılışta tekrar dener.
      AppLogger.warn(_tag, error, stack);
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    if (_disposed) return;
    for (final PurchaseDetails purchase in purchases) {
      final String sku = purchase.productID;
      final bool unlocked =
          purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored;
      if (!AdConstants.premiumSkus.contains(sku) || !unlocked) continue;

      // Yalnızca mağazadan gelen, doğrulama verisi dolu olaylar hak verir.
      // Boş token, istemci tarafından üretilmiş sahte bir olaydır.
      final String token = purchase.verificationData.serverVerificationData;
      if (token.trim().isEmpty) {
        _report('IAP_VERIFICATION_DATA_MISSING');
        continue;
      }

      if (!_purchased.contains(sku)) {
        // Persist before acknowledgement. An interrupted write must remain
        // recoverable from the store's unacknowledged transaction on restart.
        bool persisted = false;
        for (
          int attempt = 0;
          attempt < _persistAttempts && !persisted;
          attempt++
        ) {
          try {
            await _persistPurchases(<String>{..._purchased, sku});
            persisted = true;
          } on Object catch (error, stack) {
            AppLogger.warn(_tag, error, stack);
          }
        }
        if (!persisted) {
          // Transaction is left unacknowledged; surface the failure instead of
          // silently pretending the entitlement was saved.
          _report('IAP_PERSISTENCE_FAILED');
          continue;
        }
        _purchased.add(sku);
        if (!_controller.isClosed) _controller.add(purchasedSkus);
      }
      if (purchase.pendingCompletePurchase) {
        try {
          await _store
              .completePurchase(purchase)
              .timeout(const Duration(seconds: 15));
        } on Object catch (error, stack) {
          AppLogger.warn(_tag, error, stack);
        }
      }
    }
    if (!_controller.isClosed) _controller.add(purchasedSkus);
  }

  @override
  Future<bool> buy(String sku) async {
    await initialize();
    if (!AdConstants.premiumSkus.contains(sku)) return false;
    if (_purchased.contains(sku)) return true;

    try {
      final bool available = await _store.isAvailable().timeout(
        const Duration(seconds: 3),
        onTimeout: () => false,
      );
      if (!available) {
        _report(iapStoreUnavailable);
        return false;
      }
      final ProductDetailsResponse response = await _store
          .queryProductDetails(<String>{sku})
          .timeout(const Duration(seconds: 10));
      if (response.productDetails.isEmpty) return false;
      final ProductDetails detail = response.productDetails.first;
      if (detail.price.isNotEmpty) _prices[detail.id] = detail.price;
      return await _store.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: detail),
      );
    } on TimeoutException catch (error, stack) {
      _report(iapStoreUnavailable);
      AppLogger.warn(_tag, error, stack);
      return false;
    } on Object catch (error, stack) {
      AppLogger.warn(_tag, error, stack);
      return false;
    }
  }

  @override
  Future<void> restore() async {
    await initialize();
    try {
      final bool available = await _store.isAvailable().timeout(
        const Duration(seconds: 3),
        onTimeout: () => false,
      );
      if (!available) {
        _report(iapStoreUnavailable);
        return;
      }
      await _store.restorePurchases().timeout(const Duration(seconds: 10));
    } on TimeoutException catch (error, stack) {
      _report(iapStoreUnavailable);
      AppLogger.warn(_tag, error, stack);
    } on Object catch (error, stack) {
      // Kullanıcıya hata mesajı gösterilmez; ürünler yeniden denenebilir.
      AppLogger.warn(_tag, error, stack);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    if (!_controller.isClosed) unawaited(_controller.close());
    if (!_errors.isClosed) unawaited(_errors.close());
  }
}

/// Testler ve mağaza bağlantısı olmayan akışlar için IAP repository'si.
class FakeIapRepository implements IapRepository {
  /// Testlerde kullanılan kararlı fiyatlar; mağaza yoksa [prices] boş verilir.
  static const Map<String, String> defaultPrices = <String, String>{
    AdConstants.sageSku: '₺149',
    AdConstants.blossomSku: '₺149',
  };

  FakeIapRepository({
    Set<String> purchased = const <String>{},
    this.storeUnavailable = false,
    Map<String, String> prices = defaultPrices,
  }) : _purchased = <String>{...purchased},
       _prices = <String, String>{...prices};

  final Set<String> _purchased;
  final Map<String, String> _prices;
  final StreamController<Set<String>> _controller =
      StreamController<Set<String>>.broadcast();
  final StreamController<String> _errors = StreamController<String>.broadcast();

  /// Testlerde gerçek mağaza timeout'unu taklit eder.
  final bool storeUnavailable;

  @override
  String? lastError;

  @override
  Set<String> get purchasedSkus => Set<String>.from(_purchased);

  @override
  Stream<Set<String>> get purchased => _controller.stream;

  @override
  Map<String, String> get productPrices =>
      Map<String, String>.unmodifiable(_prices);

  @override
  Stream<String> get errors => _errors.stream;

  @override
  bool isPurchased(String sku) => _purchased.contains(sku);

  void _report(String code) {
    lastError = code;
    if (!_errors.isClosed) _errors.add(code);
  }

  /// Testlerde doğrulama/kalıcılık hatalarını beslemek için kullanılır.
  void reportError(String code) => _report(code);

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> buy(String sku) async {
    if (!AdConstants.premiumSkus.contains(sku)) return false;
    if (storeUnavailable) {
      _report(iapStoreUnavailable);
      return false;
    }
    _purchased.add(sku);
    if (!_controller.isClosed) _controller.add(purchasedSkus);
    return true;
  }

  @override
  Future<void> restore() async {
    if (storeUnavailable) {
      _report(iapStoreUnavailable);
      return;
    }
    if (!_controller.isClosed) _controller.add(purchasedSkus);
  }

  @override
  void dispose() {
    if (!_controller.isClosed) unawaited(_controller.close());
    if (!_errors.isClosed) unawaited(_errors.close());
  }
}
