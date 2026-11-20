import 'package:flutter/services.dart';

/// Uygulama genelinde tek dokunsal geri bildirim kapısı.
///
/// Ayarlar ekranındaki `memoria_haptics_enabled` tercihi [enabled] alanına
/// yazılır; tüm etkileşimler bu facade üzerinden geçer. Böylece "kapalı"
/// seçeneği gerçekten sessizdir ve her yerde aynı desen kullanılır.
abstract final class MemoriaFeedback {
  static bool enabled = true;

  static void selection() {
    if (enabled) HapticFeedback.selectionClick();
  }

  static void light() {
    if (enabled) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (enabled) HapticFeedback.mediumImpact();
  }

  static void heavy() {
    if (enabled) HapticFeedback.heavyImpact();
  }
}
