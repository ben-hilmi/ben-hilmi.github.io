import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/ad_constants.dart';
import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/constants/theme_extras.dart';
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

  test('premium temaların v120 zemin ve vurgu renkleri korunur', () {
    expect(AppThemes.sage.appBg, const Color(0xFF131B15));
    expect(AppThemes.sage.highlight, const Color(0xFFA8B99F));
    expect(AppThemes.blossom.appBg, const Color(0xFFFFF8F5));
    expect(AppThemes.blossom.highlight, const Color(0xFFE85D88));
  });

  test('tema notları, saatleri ve gezinme ikonları okunur', () {
    double contrast(Color color, Color surface) {
      final double foreground = Color.alphaBlend(
        color,
        surface,
      ).computeLuminance();
      final double background = surface.computeLuminance();
      return foreground > background
          ? (foreground + .05) / (background + .05)
          : (background + .05) / (foreground + .05);
    }

    for (final ThemeTokens theme in AppThemes.all) {
      final Color card = Color.alphaBlend(theme.cardBgFocus, theme.appBg);
      final Color note = Color.alphaBlend(theme.entryBg, card);
      final Color navigation = Color.alphaBlend(
        Color.lerp(theme.cardBgFocus, theme.navButtonBg, .48)!,
        card,
      );
      final Color panel = Color.alphaBlend(theme.modalBg, theme.appBg);
      expect(
        contrast(theme.entryText, note),
        greaterThanOrEqualTo(4.5),
        reason: theme.id,
      );
      expect(
        contrast(theme.entryTime, note),
        greaterThanOrEqualTo(4.5),
        reason: theme.id,
      );
      expect(
        contrast(theme.extras.modalText, panel),
        greaterThanOrEqualTo(4.5),
        reason: theme.id,
      );
      expect(
        contrast(theme.navigationIcon ?? theme.foreground, navigation),
        greaterThanOrEqualTo(3),
        reason: theme.id,
      );
    }
  });

  test('blossom odak, hiyerarşi ve tehlike renkleri erişilebilir', () {
    final ThemeTokens t = AppThemes.blossom;
    double contrast(Color a, Color b) {
      final double x = a.computeLuminance();
      final double y = b.computeLuminance();
      return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
    }

    // Klavye odağı M3'te en az 3:1 olmalı (eski accent yalnızca 2.8:1'di).
    expect(contrast(t.focusOutline, t.cardBgFocus), greaterThanOrEqualTo(3));
    expect(t.toThemeData().focusColor.a, greaterThanOrEqualTo(.5));

    // İkincil metin hem normal hem odaklı yüzeyde AA sağlamalı.
    expect(contrast(t.secondaryText, t.cardBg), greaterThanOrEqualTo(4.5));
    expect(contrast(t.secondaryText, t.cardBgFocus), greaterThanOrEqualTo(4.5));

    // Odaklı kart yüzeyi normalden algısal olarak ayrışmalı.
    expect(
      (t.cardBg.g * 255).round() - (t.cardBgFocus.g * 255).round(),
      greaterThanOrEqualTo(10),
    );

    // Silme rengi vurgudan farklı bir hue'e taşınmalı (eski ~1°, yeni ~22°).
    double hue(Color c) {
      final double r = c.r * 255, g = c.g * 255, b = c.b * 255;
      final double max = r > g ? (r > b ? r : b) : (g > b ? g : b);
      final double min = r < g ? (r < b ? r : b) : (g < b ? g : b);
      final double d = max - min;
      if (d == 0) return 0;
      final double h = max == r
          ? 60 * (((g - b) / d) % 6)
          : max == g
          ? 60 * (((b - r) / d) + 2)
          : 60 * (((r - g) / d) + 4);
      return h < 0 ? h + 360 : h;
    }

    final double delta = (hue(t.highlight) - hue(t.danger)).abs();
    expect(delta > 180 ? 360 - delta : delta, greaterThan(15));
  });

  test('yalnızca glass arka plan gradyanı ve kart blur kullanır', () {
    expect(AppThemes.light.appBgGradient, isNull);
    expect(AppThemes.blossom.cardBlur, 0);
    expect(AppThemes.glass.appBgGradient, hasLength(3));
    expect(AppThemes.glass.appBgGradient!.first, const Color(0xFFEEE7DA));
    expect(AppThemes.glass.cardBlur, 16);
    expect(AppThemes.glass.sendBgGradient!.last, const Color(0xFF805C2A));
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
