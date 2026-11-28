import 'package:material_ui/material_ui.dart';

/// Memoria tipografi token sistemi (Design Spec §1.2).
///
/// 7 sabit kademeli tipografi ölçeği:
/// - `display` (26): Gün tarihi, kart başlığı
/// - `title` (20): Modal başlığı, marka
/// - `heading` (17): Island / grup başlığı
/// - `body` (15): Not metni, ana içerik, açıklama
/// - `label` (13): Butonlar, satır etiketleri
/// - `caption` (11): Zaman damgası, sayaçlar, alt bilgiler
/// - `overline` (10): Küçük büyük-harf etiketler
abstract final class AppType {
  static const TextStyle display = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w600,
    height: 1.15,
    letterSpacing: -0.26,
  );

  static const TextStyle title = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.25,
    letterSpacing: -0.20,
  );

  static const TextStyle heading = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: 0,
  );

  static const TextStyle body = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.5,
    letterSpacing: 0,
  );

  static const TextStyle label = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.35,
    letterSpacing: 0.13,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0.22,
  );

  static const TextStyle overline = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    height: 1.4,
    letterSpacing: 1.2,
  );
}
