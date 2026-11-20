import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'package:memoria_flutter/core/constants/ad_constants.dart';
import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/repositories/iap_repository_impl.dart';

/// Gerçek plugin'i hiç kurmadan [StoreIapRepository] akışlarını besleyen fake.
class _FakeIapStore implements IapStore {
  final StreamController<List<PurchaseDetails>> purchases =
      StreamController<List<PurchaseDetails>>.broadcast();

  int restoreCalls = 0;
  int completeCalls = 0;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => purchases.stream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async =>
      ProductDetailsResponse(
        productDetails: const <ProductDetails>[],
        notFoundIDs: identifiers.toList(),
      );

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    restoreCalls++;
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async =>
      true;

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completeCalls++;
  }

  void close() => purchases.close();
}

_FakeIapStore _installFakeStore() {
  final _FakeIapStore store = _FakeIapStore();
  addTearDown(store.close);
  return store;
}

PurchaseDetails _purchase(String sku, PurchaseStatus status) => PurchaseDetails(
      productID: sku,
      status: status,
      transactionDate: '0',
      verificationData: PurchaseVerificationData(
        localVerificationData: 'local',
        serverVerificationData: 'server',
        source: 'test',
      ),
    );

void main() {
  test('premium SKU satın alınca stream güncellenir', () async {
    final FakeIapRepository iap = FakeIapRepository();
    final Future<Set<String>> updated = iap.purchased.first;

    expect(await iap.buy(AdConstants.blossomSku), isTrue);
    expect((await updated).contains(AdConstants.blossomSku), isTrue);
    expect(iap.isPurchased(AdConstants.blossomSku), isTrue);
    iap.dispose();
  });

  test('bilinmeyen SKU reddedilir', () async {
    final FakeIapRepository iap = FakeIapRepository();
    expect(await iap.buy('unknown_sku'), isFalse);
    expect(iap.purchasedSkus, isEmpty);
    iap.dispose();
  });

  test('restore mevcut satın alımları yeniden yayınlar', () async {
    final FakeIapRepository iap = FakeIapRepository(
      purchased: <String>{AdConstants.sageSku},
    );
    final Future<Set<String>> restored = iap.purchased.first;
    await iap.restore();
    expect(await restored, contains(AdConstants.sageSku));
    iap.dispose();
  });

  test('SKU → tema eşlemesi yayınlanan AAB ile aynı', () {
    expect(AdConstants.sageSku, 'theme_adacayi');
    expect(AdConstants.blossomSku, 'theme_sakura');
    expect(AdConstants.themeIdForSku(AdConstants.sageSku), 'sage');
    expect(AdConstants.themeIdForSku(AdConstants.blossomSku), 'blossom');
    expect(AdConstants.themeIdForSku('other'), isNull);
    expect(AdConstants.skuForThemeId('blossom'), AdConstants.blossomSku);
  });

  test('soğuk açılışta kalıcı SKU tercihlerden yüklenir', () async {
    final _FakeIapStore platform = _installFakeStore();
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore(
      <String, String>{
        AppConstants.prefPurchasedSkus:
            jsonEncode(<String>[AdConstants.sageSku]),
      },
    );
    final StoreIapRepository iap = StoreIapRepository(
      store: platform,
      preferences: prefs,
    );
    addTearDown(iap.dispose);

    await iap.initialize();

    expect(iap.isPurchased(AdConstants.sageSku), isTrue);
    expect(platform.restoreCalls, 0);
  });

  test('purchased/restored olayı SKUları kalıcıya yazar', () async {
    final _FakeIapStore platform = _installFakeStore();
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final StoreIapRepository iap = StoreIapRepository(
      store: platform,
      preferences: prefs,
    );
    addTearDown(iap.dispose);
    await iap.initialize();

    platform.purchases.add(<PurchaseDetails>[
      _purchase(AdConstants.blossomSku, PurchaseStatus.purchased),
    ]);
    await pumpEventQueue();

    expect(iap.isPurchased(AdConstants.blossomSku), isTrue);
    final Object? decoded = jsonDecode(
      await prefs.read(AppConstants.prefPurchasedSkus) ?? '[]',
    );
    expect(decoded, isA<List<Object?>>());
    expect(decoded, contains(AdConstants.blossomSku));
    expect(platform.completeCalls, 0);
  });

  test('restored olayı da kalıcıya yazılır ve tamamlanır', () async {
    final _FakeIapStore platform = _installFakeStore();
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final StoreIapRepository iap = StoreIapRepository(
      store: platform,
      preferences: prefs,
    );
    addTearDown(iap.dispose);
    await iap.initialize();

    final PurchaseDetails restored =
        _purchase(AdConstants.sageSku, PurchaseStatus.restored)
          ..pendingCompletePurchase = true;
    platform.purchases.add(<PurchaseDetails>[restored]);
    await pumpEventQueue();

    expect(iap.isPurchased(AdConstants.sageSku), isTrue);
    expect(platform.completeCalls, 1);
    expect(
      jsonDecode(await prefs.read(AppConstants.prefPurchasedSkus) ?? '[]'),
      contains(AdConstants.sageSku),
    );
  });

  test('kalıcı SKU yoksa açılışta bir kez restore dener', () async {
    final _FakeIapStore platform = _installFakeStore();
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final StoreIapRepository iap = StoreIapRepository(
      store: platform,
      preferences: prefs,
    );
    addTearDown(iap.dispose);

    await iap.initialize();
    await pumpEventQueue();
    expect(platform.restoreCalls, 1);

    await iap.initialize();
    expect(platform.restoreCalls, 1);

    // Kullanıcı el ile geri yüklemeyi seçerse yeni bir deneme yapılır.
    await iap.restore();
    expect(platform.restoreCalls, 2);
  });
}
