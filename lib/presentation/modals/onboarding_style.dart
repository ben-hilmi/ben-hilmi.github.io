import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/semantic_colors.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';

// Yalnızca bu modülde kullanılan, geometri token'larından türetilen yarıçaplar.
const double onboardingRadiusXs = MemoriaGeometry.modalRadiusCompact * .3; // 6
const double onboardingRadiusSm = MemoriaGeometry.modalRadiusCompact * .5; // 10
const double onboardingRadiusMd = MemoriaGeometry.modalRadiusCompact * .6; // 12
const double onboardingRadiusLg = MemoriaGeometry.modalRadiusCompact * .8; // 16

/// Vite `onboardingStyles(theme)`. Tüm renkler tema token'larından türetilir.
class OnboardingStyle {
  OnboardingStyle(this.tokens);

  final ThemeTokens tokens;

  bool get isDark => tokens.isDark;

  /// Tek scrim kaynağı: ortak modal kabuğuyla aynı token.
  Color get scrim => tokens.extras.modalOverlay;
  Color get cardBg => tokens.modalBg;
  Color get cardBorder => tokens.extras.modalBorder;
  Color get cardShadow => tokens.extras.modalShadow;

  Color get titleColor => tokens.extras.modalText;
  Color get descColor => tokens.extras.modalSubtext;
  Color get highlightTextColor => tokens.extras.modalText;

  Color get highlightsBg => tokens.accentSoft;
  Color get highlightsBorder => tokens.accentBorder;

  Color get badgeBg => ThemeAccents.accentAlpha(tokens.id, .12);
  Color get badgeColor => isDark ? tokens.highlight : tokens.accentStrong;
  Color get badgeBorder => ThemeAccents.accentAlpha(tokens.id, .35);

  Color get skipBtnBg => tokens.accentSoft;
  Color get skipBtnBorder => tokens.accentBorder;
  Color get skipBtnColor => tokens.foreground;

  Color get backBtnBg => tokens.accentSoft;
  Color get backBtnBorder => tokens.accentBorder;
  Color get backBtnColor => tokens.foreground;

  Color get divider => tokens.navBorder;

  /// 8px göstergeler için modalHandle (1.3–1.9:1) görünmez; AA-safe token.
  Color get dotInactive => tokens.secondaryText;

  AccessibleAccentFill get ctaFill =>
      ThemeAccents.accessibleAccentFill(tokens.id);
  Color get ctaStart => ctaFill.start;
  Color get ctaEnd => ctaFill.end;
  Color get ctaText => ctaFill.color;

  // Demo kartlarının dekoratif renkleri de tema aksanından gelir.
  Color get demoVioletBg =>
      ThemeAccents.accentAlpha(tokens.id, isDark ? .30 : .12);
  Color get demoVioletBorder => ThemeAccents.accentAlpha(tokens.id, .45);
  Color get demoBlueBg => tokens.accentSoft;
  Color get demoBlueBorder => tokens.accentBorder;
  Color get demoGold => MemoriaSemanticColors.warning(tokens.id);
  Color get demoShadow => tokens.cardShadow;
}
