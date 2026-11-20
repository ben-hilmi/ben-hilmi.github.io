import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/ad_constants.dart';
import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';

void main() {
  test('AAB shipping 6 teması birebir mevcut', () {
    expect(
      AppThemes.all.map((ThemeTokens t) => t.id).toList(),
      AppConstants.themeIds,
    );
    expect(AppThemes.all, hasLength(6));
  });

  test('midnight vurgusu altın #ffc850, zemin #18181d', () {
    expect(AppThemes.midnight.highlight, const Color(0xFFFFC850));
    expect(AppThemes.midnight.appBg, const Color(0xFF18181D));
  });

  test('premium tema renkleri AAB tokenlarıyla aynı', () {
    expect(AppThemes.sage.appBg, const Color(0xFF131B15));
    expect(AppThemes.sage.cardBg, const Color(0xFF1C2B20));
    expect(AppThemes.sage.highlight, const Color(0xFFA8B99F));
    expect(AppThemes.blossom.appBg, const Color(0xFFFFF8F5));
    expect(AppThemes.blossom.cardBg, const Color(0xFFFCECF1));
    expect(AppThemes.blossom.highlight, const Color(0xFFE85D88));
  });

  test('yalnızca glass arka plan gradyanı ve kart blur kullanır', () {
    expect(AppThemes.light.appBgGradient, isNull);
    expect(AppThemes.blossom.cardBlur, 0);
    expect(AppThemes.glass.appBgGradient, hasLength(3));
    expect(
      AppThemes.glass.appBgGradient!.first,
      const Color(0xFFEEE7DA),
    );
    expect(AppThemes.glass.cardBlur, 16);
    expect(
      AppThemes.glass.sendBgGradient!.last,
      const Color(0xFF805C2A),
    );
  });

  test('gerçek Play Store SKU kimlikleri', () {
    expect(AdConstants.sageSku, 'theme_adacayi');
    expect(AdConstants.blossomSku, 'theme_sakura');
    expect(AdConstants.themeIdForSku(AdConstants.sageSku), 'sage');
    expect(AdConstants.themeIdForSku(AdConstants.blossomSku), 'blossom');
    expect(AdConstants.skuForThemeId('sage'), AdConstants.sageSku);
  });

  test('geçmiş tema kimlikleri AAB kimliklerine çevrilir', () {
    expect(AppThemes.byId('sage').id, 'sage');
    expect(AppThemes.byId('unknown').id, 'midnight');
  });
}
