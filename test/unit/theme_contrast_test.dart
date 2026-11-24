import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:memoria_flutter/core/constants/theme_accents.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';

void main() {
  test('tüm temalarda editoryal metin yüzeyleri AA (4.5:1) sağlar', () {
    for (final ThemeTokens t in AppThemes.all) {
      final List<({String role, Color foreground, Color surface})> pairs =
          <({String role, Color foreground, Color surface})>[
        (
          role: 'date/card',
          foreground: t.dateText,
          surface: t.cardBg,
        ),
        (
          role: 'date/focus',
          foreground: t.dateText,
          surface: t.cardBgFocus,
        ),
        (
          role: 'entry',
          foreground: t.entryText,
          surface: t.entryBg,
        ),
        (
          role: 'empty/focus',
          foreground: t.emptyText,
          surface: t.cardBgFocus,
        ),
        (
          role: 'nav/focus',
          foreground: t.navigationIcon ?? t.foreground,
          surface: t.cardBgFocus,
        ),
        (
          role: 'secondary/focus',
          foreground: t.secondaryText,
          surface: t.cardBgFocus,
        ),
        (
          role: 'weekday/focus',
          foreground: t.dayText,
          surface: t.cardBgFocus,
        ),
        (
          role: 'year/appBg',
          foreground: t.yearLabel,
          surface: t.appBg,
        ),
      ];
      for (final pair in pairs) {
        expect(
          contrastRatio(pair.foreground, pair.surface),
          greaterThanOrEqualTo(4.5),
          reason: '${t.id}/${pair.role}',
        );
      }
    }
  });
}
