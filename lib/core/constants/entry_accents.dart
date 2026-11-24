import 'package:material_ui/material_ui.dart';

import 'theme_extras.dart';
import 'theme_tokens.dart';

/// Bir notun renk kimliği için tek doğruluk kaynağı.
///
/// Daha önce aynı palet `day_card.dart`, `timeline_modal.dart` ve
/// `day_entry_menu.dart` içinde üç farklı değer kümesiyle tekrarlanıyordu;
/// menü yalnızca 3 rengi sunarken kart 5 rengi render ediyordu; artık menü de
/// aynı beş kimliği kullanır. Renk adları `AppStrings.colorLabel` üzerinden
/// yerelleştirilir; bu sınıfta sabit metin tutulmaz.
///
/// Tonlar Material 2'nin doygun 500 değerlerinden, tüm temalarla (özellikle
/// sakura) uyumlu daha düşük kromalı, eşit parlaklıkta değerlere taşınmıştır.
class EntryAccent {
  const EntryAccent({
    required this.id,
    required this.rail,
    required this.surface,
  });

  /// `JournalEntry.color` alanında saklanan kimlik. `null` = varsayılan.
  final String id;
  final Color rail;
  final Color surface;

  static const EntryAccent yellow = EntryAccent(
    id: 'yellow',
    rail: Color(0xFF8A6A16),
    surface: Color(0xFFC9971E),
  );
  static const EntryAccent red = EntryAccent(
    id: 'red',
    rail: Color(0xFFB0474F),
    surface: Color(0xFFD2565C),
  );
  static const EntryAccent blue = EntryAccent(
    id: 'blue',
    rail: Color(0xFF4E7CA6),
    surface: Color(0xFF3F88C0),
  );
  static const EntryAccent green = EntryAccent(
    id: 'green',
    rail: Color(0xFF4A8060),
    surface: Color(0xFF3F9B69),
  );
  static const EntryAccent purple = EntryAccent(
    id: 'purple',
    rail: Color(0xFF7C5A9E),
    surface: Color(0xFF9163B8),
  );

  static const List<EntryAccent> all = <EntryAccent>[
    yellow,
    red,
    blue,
    green,
    purple,
  ];

  static EntryAccent? of(String? id) {
    for (final EntryAccent accent in all) {
      if (accent.id == id) return accent;
    }
    return null;
  }

  /// Web `getEntryBg`: açık temalarda %22, koyu temalarda %12, sonra 1/3 azaltma.
  static Color background(String? id, ThemeTokens tokens) {
    final EntryAccent? accent = of(id);
    if (accent == null) {
      return tokens.accentStrong.withValues(alpha: _alpha(tokens));
    }
    return accent.surface.withValues(alpha: _alpha(tokens));
  }

  static double _alpha(ThemeTokens tokens) {
    final bool isLight =
        tokens.id == 'light' || tokens.id == 'glass' || tokens.id == 'blossom';
    final double base = isLight ? 0.22 : 0.12;
    return 1 - (1 - base) * 2 / 3;
  }
}
