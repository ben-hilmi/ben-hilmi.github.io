import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/domain/entities/ad_native.dart';

void main() {
  test('native reklam seçenekleri tema ve 7 dil metnini taşır', () {
    for (final String language in const <String>[
      'tr',
      'en',
      'de',
      'ja',
      'ko',
      'zh',
      'pt',
    ]) {
      final AppStrings strings = AppStrings(language);
      final AdNativeStyle style = AdNativeStyle(
        background: 0xFF101010,
        surface: 0xFF202020,
        textPrimary: 0xFFFFFFFF,
        textSecondary: 0xFFAAAAAA,
        accent: 0xFFA8B99F,
        accentSoft: 0xFF303030,
        border: 0xFF404040,
        sponsored: strings.sponsoredContentLabel,
        dismissLabel: strings.close,
      );
      final Map<String, Object> options = style.toMap();
      expect(options['sponsored'], strings.sponsoredContentLabel);
      expect(options['dismissLabel'], strings.close);
      expect(options['badgeTextSp'], 11.0);
      expect(options['advertiserTextSp'], 11.0);
      expect(options['dismissTextSp'], 11.0);
    }
  });
}
