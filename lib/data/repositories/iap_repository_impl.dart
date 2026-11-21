import 'dart:async';
import 'dart:convert';

import 'package:in_app_purchase/in_app_purchase.dart';

import '../../core/constants/ad_constants.dart';
import '../../core/constants/app_constants.dart';
import '../../core/error/app_logger.dart';
import '../../data/datasources/preferences.dart';
import '../../domain/repositories/iap_repository.dart';

/// [StoreIapRepository] tarafından kullanılan dar mağaza sözleşmesi.
///
/// `InAppPurchase.instance` ilk erişimde yerel billing bağlantısı açar; bu
/// sözleşme testlerin gerçek plugin'i hiç kurmadan aynı akışı doğrulamasını
/// sağlar. Üretimde [_PluginIapStore] bu sözleşmeyi plugin'e devreder.
abstract interface class IapStore {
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
/// H10 (bilinen sınır): bu sınıf yalnızca istemci tarafı hak durumunu yönetir.
/// Mağaza faturası sunucuda doğrulanmaz; üretim gelir lansmanından önce
/// güvenli bir backend / receipt-validation kaynağı zorunludur. Bu sınıf
/// doğrulama yapmış gibi davranmaz, yalnızca platformun verdiği durumu kullanır.
class StoreIapRepository implements IapRepository {
  StoreIapRepository({IapStore? store, this.preferences})
    : _store = store ?? _PluginIapStore(InAppPurchase.instance);

  static const String _tag = 'IapRepository';

  final IapStore _store;
  final PreferencesStore? preferences;
  final Set<String> _purchased = <String>{};
  final StreamController<Set<String>> _controller =
      StreamController<Set<String>>.broadcast();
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
  bool isPurchased(String sku) => _purchased.contains(sku);

  @override
  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    if (_disposed) return;
    await loadCachedPurchases();
    if (_disposed) return;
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
      await _store
          .queryProductDetails(AdConstants.premiumSkus)
          .timeout(const Duration(seconds: 10));
    } on Object catch (error, stack) {
      // Store bağlantısı yoksa satın alma pasif kalır; veri etkilenmez.
      AppLogger.warn(_tag, error, stack);
    }
    // Kalıcı SKU yoksa yeniden kurulum / cihaz değişimi için tek seferlik
    // restore dene. Kullanıcı "Satın alımları geri yükle"ye basarsa ayrıca
    // restore() çalışır; tamamlama yalnızca purchase stream'inde yapılır.
    if (!_restoreAttempted && !_disposed) {
      unawaited(_tryRestoreOnStartup());
    }
  }

  /// Cold-start: önbellekteki non-consumable SKU'ları temaları açmadan önce yükle.
  Future<void> _hydratePurchases() async {
    final PreferencesStore? store = preferences;
    if (store == null) return;
    try {
      final String? raw = await store.read(AppConstants.prefPurchasedSkus);
      if (raw == null || raw.isEmpty) return;
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final Set<String> restored = <String>{
        for (final Object? item in decoded)
          if (item is String && AdConstants.premiumSkus.contains(item)) item,
      };
      if (restored.isEmpty) return;
      _purchased.addAll(restored);
      if (!_controller.isClosed) _controller.add(purchasedSkus);
    } on Object catch (error, stack) {
      AppLogger.warn(_tag, error, stack);
    }
  }

  Future<void> _persistPurchases(Set<String> purchased) async {
    final PreferencesStore? store = preferences;
    if (store == null) return;
    try {
      final List<String> skus = purchased.toList()..sort();
      await store.write(AppConstants.prefPurchasedSkus, jsonEncode(skus));
    } on Object catch (error, stack) {
      AppLogger.warn(_tag, error, stack);
      rethrow;
    }
  }

  Future<void> _tryRestoreOnStartup() async {
    if (_restoreAttempted) return;
    _restoreAttempted = true;
    try {
      await _store.restorePurchases().timeout(const Duration(seconds: 10));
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
      if (AdConstants.premiumSkus.contains(sku) &&
          unlocked &&
          !_purchased.contains(sku)) {
        // Persist before acknowledgement. An interrupted write must remain
        // recoverable from the store's unacknowledged transaction on restart.
        try {
          await _persistPurchases(<String>{..._purchased, sku});
          _purchased.add(sku);
          if (!_controller.isClosed) _controller.add(purchasedSkus);
        } on Object {
          // Leave this transaction unacknowledged. Other products in the
          // same batch still get a chance to reconcile independently.
          continue;
        }
      }
      if (purchase.pendingCompletePurchase &&
          unlocked &&
          AdConstants.premiumSkus.contains(sku)) {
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
      final ProductDetailsResponse response = await _store.queryProductDetails(
        <String>{sku},
      );
      if (response.productDetails.isEmpty) return false;
      return await _store.buyNonConsumable(
        purchaseParam: PurchaseParam(
          productDetails: response.productDetails.first,
        ),
      );
    } on Object catch (error, stack) {
      AppLogger.warn(_tag, error, stack);
      return false;
    }
  }

  @override
  Future<void> restore() async {
    await initialize();
    try {
      await _store.restorePurchases();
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
  }
}

/// Testler ve mağaza bağlantısı olmayan akışlar için IAP repository'si.
class FakeIapRepository implements IapRepository {
  FakeIapRepository({Set<String> purchased = const <String>{}})
    : _purchased = <String>{...purchased};

  final Set<String> _purchased;
  final StreamController<Set<String>> _controller =
      StreamController<Set<String>>.broadcast();

  @override
  Set<String> get purchasedSkus => Set<String>.from(_purchased);

  @override
  Stream<Set<String>> get purchased => _controller.stream;

  @override
  bool isPurchased(String sku) => _purchased.contains(sku);

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> buy(String sku) async {
    if (!AdConstants.premiumSkus.contains(sku)) return false;
    _purchased.add(sku);
    if (!_controller.isClosed) _controller.add(purchasedSkus);
    return true;
  }

  @override
  Future<void> restore() async {
    if (!_controller.isClosed) _controller.add(purchasedSkus);
  }

  @override
  void dispose() {
    if (!_controller.isClosed) unawaited(_controller.close());
  }
}
