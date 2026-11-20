import 'package:flutter/material.dart';

/// Başarı/uyarı gibi anlamsal durumların tema uyumlu renkleri.
///
/// Sistem dışı "#10B981 yeşili" / "#F59E0B sarısı" yerine tema aksanından
/// türetilen, koyu/açık temalarda okunabilir sabitler kullanılır.
abstract final class MemoriaSemanticColors {
  static const Color successDark = Color(0xFF8BE0A6);
  static const Color successLight = Color(0xFF2E7D5B);
  static const Color warningDark = Color(0xFFFFCF70);
  static const Color warningLight = Color(0xFF9A6400);

  static Color success(String themeId) =>
      _isDark(themeId) ? successDark : successLight;

  static Color warning(String themeId) =>
      _isDark(themeId) ? warningDark : warningLight;

  static bool _isDark(String themeId) => switch (themeId) {
        'sage' || 'dim' || 'midnight' => true,
        _ => false,
      };
}
