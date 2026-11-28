import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'dart:async';

/// Dokunsal geri bildirimin anlamı. Widget'lar ham darbe seçmez; niyeti
/// bildirir ve eşleme tek yerde tutulur (Design Spec §1.3).
enum FeedbackKind {
  /// Anlık dokunuş — hafif darbe.
  tap,

  /// Kayıt/onay tamamlandı — orta darbe.
  commit,

  /// Yıkıcı veya hatalı eylem — güçlü darbe.
  destructive,

  /// Gezinme/seçim — seçim tıklaması.
  nav,
}

/// [FeedbackKind] için platforma gönderilecek darbe sınıfı.
enum HapticImpact { selection, light, medium, heavy }

extension FeedbackKindImpact on FeedbackKind {
  HapticImpact get impact => switch (this) {
    FeedbackKind.tap => HapticImpact.light,
    FeedbackKind.commit => HapticImpact.medium,
    FeedbackKind.destructive => HapticImpact.heavy,
    FeedbackKind.nav => HapticImpact.selection,
  };
}

/// Uygulama genelinde tek dokunsal/ses geri bildirim kapısı.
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

  /// Tüm haptic çağrılarının geçtiği tek API.
  static void kind(FeedbackKind kind) {
    if (!enabled) return;
    switch (kind.impact) {
      case HapticImpact.selection:
        HapticFeedback.selectionClick();
      case HapticImpact.light:
        HapticFeedback.lightImpact();
      case HapticImpact.medium:
        HapticFeedback.mediumImpact();
      case HapticImpact.heavy:
        HapticFeedback.heavyImpact();
    }
  }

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
    kind(FeedbackKind.commit);
    sound('submit');
  }

  static void swipe() {
    kind(FeedbackKind.nav);
    sound('swipe');
  }

  static void yearTravel() {
    kind(FeedbackKind.commit);
    sound('year');
    if (enabled) {
      Timer(const Duration(milliseconds: 70), () {
        kind(FeedbackKind.destructive);
      });
    }
  }

  static void timeWarp() {
    kind(FeedbackKind.commit);
    sound('warp');
  }

  static void dice() {
    sound('dice');
    if (enabled) {
      for (final int delay in <int>[0, 100, 220, 350]) {
        Timer(
          Duration(milliseconds: delay),
          () => kind(delay == 350 ? FeedbackKind.commit : FeedbackKind.tap),
        );
      }
    }
  }
}
