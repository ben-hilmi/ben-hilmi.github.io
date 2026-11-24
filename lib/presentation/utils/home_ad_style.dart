import 'package:memoria_flutter/core/constants/theme_extras.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/domain/entities/ad_native.dart';

/// Tema tokenlarını native reklam görünüm stiline çeviren saf yardımcı.
///
/// `HomeDeck` içindeki tek sorumluluk, üretilen stili `_currentAdStyle`
/// alanına yazmaktır; eşleme mantığı artık widget'dan bağımsız test edilir.
abstract final class HomeDeckAdStyle {
  static AdNativeStyle fromTokens(ThemeTokens tokens, AppStrings strings) =>
      AdNativeStyle(
        background: tokens.cardBg.toARGB32(),
        surface: tokens.cardBgFocus.toARGB32(),
        textPrimary: tokens.entryText.toARGB32(),
        textSecondary: tokens.secondaryText.toARGB32(),
        accent: tokens.accentStrong.toARGB32(),
        accentSoft: tokens.accentSoft.toARGB32(),
        border: tokens.extras.cardHeaderBorder.toARGB32(),
        sponsored: strings.sponsoredContentLabel,
        dismissLabel: strings.close,
      );
}
