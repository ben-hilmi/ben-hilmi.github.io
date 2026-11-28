import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/ad_constants.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';

import '../helpers/faz3_app.dart';

void main() {
  testWidgets('SKU satın alımı premium temayı kalıcı açar', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('theme_blossom')));
    await tester.tap(find.byKey(const Key('theme_blossom')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('buy_button_theme_sakura')),
    );
    await tester.tap(
      find.byKey(const Key('buy_button_${AdConstants.blossomSku}')),
    );
    await tester.pumpAndSettle();

    expect(bundle.iap.isPurchased(AdConstants.blossomSku), isTrue);
    expect(bundle.theme.isUnlocked('blossom'), isTrue);
    expect(find.byIcon(Icons.check_circle), findsWidgets);
  });

  testWidgets('premium ürün kartı fiyatı ve faydaları gösterir', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('theme_blossom')));
    await tester.tap(find.byKey(const Key('theme_blossom')));
    await tester.pumpAndSettle();

    final String sku = AdConstants.blossomSku;
    expect(find.byKey(Key('premium_card_$sku')), findsOneWidget);
    expect(find.byKey(Key('premium_price_$sku')), findsOneWidget);
    expect(find.text(bundle.iap.productPrices[sku]!), findsOneWidget);
    expect(find.text(AppStrings.tr.premiumBenefitPermanent), findsWidgets);
    expect(find.text(AppStrings.tr.premiumBenefitThemes), findsWidgets);
  });

  testWidgets('mağaza fiyatı yoksa kart fiyatı gizler, satın alma kalır', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App(
      iapPrices: const <String, String>{},
    );
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('theme_blossom')));
    await tester.tap(find.byKey(const Key('theme_blossom')));
    await tester.pumpAndSettle();

    final String sku = AdConstants.blossomSku;
    expect(find.byKey(Key('premium_card_$sku')), findsOneWidget);
    expect(find.byKey(Key('premium_price_$sku')), findsNothing);
    expect(find.byKey(Key('buy_button_$sku')), findsOneWidget);
    expect(find.text(AppStrings.tr.premiumBenefitPermanent), findsWidgets);
  });

  testWidgets('satın alımları geri yükleme akışı tetiklenir', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App(
      purchasedThemes: <String>{'sage'},
    );
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();
    expect(bundle.theme.isUnlocked('sage'), isTrue);

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_more_options')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('iap_restore')),
      180,
      scrollable: find.descendant(
        of: find.byKey(const Key('settings_scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(find.byKey(const Key('iap_restore')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('iap_restore')));
    await tester.pumpAndSettle();

    expect(bundle.iap.isPurchased(AdConstants.sageSku), isTrue);
  });

  testWidgets('ödül reklamı tamamlanmazsa tema kilitli kalır', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App(rewardedSucceeds: false);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme_blossom')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('reward_unlock')));
    await tester.tap(find.byKey(const Key('reward_unlock')));
    await tester.pumpAndSettle();

    expect(bundle.ads.rewardedShows, 1);
    expect(bundle.theme.isUnlocked('blossom'), isFalse);
    expect(find.text('Ödül reklamı tamamlanamadı'), findsOneWidget);
  });

  testWidgets('mağaza kullanılamıyorsa satın alma sonrası uyarı gösterilir', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App(iapStoreUnavailable: true);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('theme_blossom')));
    await tester.tap(find.byKey(const Key('theme_blossom')));
    await tester.pumpAndSettle();

    final Finder buyButton = find.byKey(
      Key('buy_button_${AdConstants.blossomSku}'),
    );
    await tester.ensureVisible(buyButton);
    await tester.tap(buyButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('iap_store_unavailable')), findsOneWidget);
    expect(find.text(AppStrings.tr.storeUnavailable), findsOneWidget);
    expect(bundle.theme.isUnlocked('blossom'), isFalse);
    expect(tester.widget<TextButton>(buyButton).onPressed, isNotNull);
  });

  testWidgets('doğrulama/kalıcılık hatası genel satın alma uyarısı gösterir', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('theme_blossom')));
    await tester.tap(find.byKey(const Key('theme_blossom')));
    await tester.pumpAndSettle();

    bundle.iap.reportError('IAP_PERSISTENCE_FAILED');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('iap_error')), findsOneWidget);
    expect(find.text(AppStrings.tr.purchaseFailed), findsOneWidget);
    expect(bundle.theme.isUnlocked('blossom'), isFalse);
  });
}
