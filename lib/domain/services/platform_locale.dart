import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android per-app locale köprüsü (A12).
///
/// Uygulama içinde seçilen dil, Android 33+ `LocaleManager` üzerinden launcher
/// adını ve bildirim kanallarını da aynı dile taşır. Desteklenmeyen host'larda
/// sessizce no-op; izin/hata durumunda Dart akışı bozulmaz.
class PlatformLocale {
  const PlatformLocale._();

  static const String channelName = 'com.memoriacards.app/platform';
  static const MethodChannel _channel = MethodChannel(channelName);

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> setLanguage(String language) async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<void>('locale.set', <String, Object>{
        'language': language,
      });
    } on PlatformException {
      // Native locale yöneticisi bu cihazda yok; Flutter dil seçimi yine de
      // uygulanır.
    } on MissingPluginException {
      // Test host'u veya Windows/masaüstü.
    }
  }
}
