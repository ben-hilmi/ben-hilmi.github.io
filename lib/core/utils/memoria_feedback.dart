import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

import 'dart:async';

/// Uygulama genelinde tek dokunsal geri bildirim kapısı.
///
/// Ayarlar ekranındaki `memoria_haptics_enabled` tercihi [enabled] alanına
/// yazılır; tüm etkileşimler bu facade üzerinden geçer. Böylece "kapalı"
/// seçeneği gerçekten sessizdir ve her yerde aynı desen kullanılır.
abstract final class MemoriaFeedback {
  static bool enabled = true;
  static bool soundEnabled = true;
  static bool nativeEnabled = false;
  static const MethodChannel _channel = MethodChannel(
    'com.memoriacards.app/platform',
  );
  static void sound(String kind) {
    if (!nativeEnabled ||
        !soundEnabled ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    unawaited(
      _channel
          .invokeMethod<void>('sound.play', <String, String>{'kind': kind})
          .catchError((Object _) {}),
    );
  }

  static void submitted() {
    medium();
    sound('submit');
  }

  static void swipe() {
    selection();
    sound('swipe');
  }

  static void yearTravel() {
    medium();
    sound('year');
    if (enabled) Timer(const Duration(milliseconds: 70), heavy);
  }

  static void timeWarp() {
    medium();
    sound('warp');
  }

  static void dice() {
    sound('dice');
    if (enabled) {
      for (final int delay in <int>[0, 100, 220, 350]) {
        Timer(Duration(milliseconds: delay), delay == 350 ? medium : light);
      }
    }
  }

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
