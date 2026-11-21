import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_accents.dart';

void main() {
  test('accentColor temel, güçlü ve kenar rollerini doğru döner', () {
    expect(ThemeAccents.accentColor('light'), const Color(0xFF6D50AD));
    expect(
      ThemeAccents.accentColor('light', role: 'strong'),
      const Color(0xFF513783),
    );
    expect(
      ThemeAccents.accentColor('glass', role: 'edge'),
      const Color(0xFFB88A45),
    );
    // Bilinmeyen tema Vite'ta `dim`e düşer.
    expect(ThemeAccents.accentColor('bilinmeyen'), const Color(0xFFC8AFFF));
  });

  test('accentAlpha ve accentCaret şeffaflık ve özel imleç uygular', () {
    final Color a = ThemeAccents.accentAlpha('sage', .35);
    expect((a.a * 255.0).round().clamp(0, 255), (0.35 * 255).round());
    expect((a.r * 255.0).round().clamp(0, 255), 0xA8);
    expect(ThemeAccents.accentCaret('dim'), const Color(0xFFFFFFFF));
    expect(
      (ThemeAccents.accentCaret('glass').a * 255.0).round().clamp(0, 255),
      (0.95 * 255).round(),
    );
  });

  test('parseColor tüm Vite biçimlerini çözer', () {
    expect(parseColor('#fff'), <double>[255, 255, 255, 1]);
    expect(parseColor('#6d50ad80')[3], closeTo(128 / 255, 0.01));
    expect(parseColor('rgba(39, 33, 24, 0.95)'), <double>[39, 33, 24, .95]);
    expect(parseColor('transparent'), <double>[0, 0, 0, 0]);
    expect(() => parseColor('currentColor'), throwsArgumentError);
  });

  test('mixColors ve contrastRatio Vite eşikleriyle uyumlu', () {
    expect(mixColors(Colors.white, Colors.black, 1), Colors.white);
    expect(mixColors(Colors.white, Colors.black, 0), Colors.black);
    expect(contrastRatio(Colors.white, Colors.black), closeTo(21, 0.1));
    expect(contrastRatio(Colors.white, Colors.white), closeTo(1, 0.01));
  });

  test('accessibleAccentFill 4.5:1 kontrast eşiğini sağlar', () {
    for (final String theme in <String>[
      'light',
      'sage',
      'dim',
      'midnight',
      'glass',
      'blossom',
    ]) {
      final AccessibleAccentFill fill = ThemeAccents.accessibleAccentFill(
        theme,
      );
      final double worst = <double>[
        contrastRatio(fill.color, fill.start),
        contrastRatio(fill.color, fill.end),
        contrastRatio(fill.color, mixColors(fill.start, fill.end, .5)),
      ].reduce((double a, double b) => a < b ? a : b);
      expect(worst, greaterThanOrEqualTo(4.49), reason: theme);
    }
  });
}
