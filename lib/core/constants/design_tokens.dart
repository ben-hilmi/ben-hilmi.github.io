import 'package:material_ui/material_ui.dart';

/// P1 tasarım vakfı: boşluk, köşe, derinlik ve hareket için tek token aileleri.
///
/// Değerler yayınlanan v120 görünümünden alınmıştır; mevcut ekranların
/// piksellerini değiştirmeden tekrar eden sihirli sayıları tek kaynağa bağlar.
/// `MemoriaGeometry` gibi eski sabit kümeleri bu ailelerin alias'ıdır; yeni
/// kod doğrudan sayı yazmak yerine bu aileleri kullanır.
abstract final class MemoriaSpacing {
  /// 4dp — sık ikon/metin aralığı.
  static const double xs = 4;

  /// 8dp — sıkı grup içi aralık.
  static const double sm = 8;

  /// 16dp — varsayılan bölüm aralığı.
  static const double md = 16;

  /// 24dp — bölüm/grup ayrımı.
  static const double lg = 24;

  /// 32dp — geniş ekran panellerinin iç boşluğu.
  static const double xl = 32;
}

/// Üç köşe hiyerarşisi: kontrol < kart < modal.
abstract final class MemoriaRadius {
  static const double chip = 12;
  static const double control = 20;
  static const double card = 28;
  static const double modal = 24;
}

/// Üç gölge seviyesi + modal katmanı; blur/offset çiftleri ayrılmaz.
abstract final class MemoriaElevation {
  static const double subtleBlur = 6;
  static const double subtleOffset = 2;
  static const double raisedBlur = 9;
  static const double raisedOffset = 3;
  static const double focusedBlur = 14;
  static const double focusedOffset = 4;
  static const double overlayBlur = 32;
  static const double overlayOffset = 12;

  static BoxShadow subtle(Color color) => BoxShadow(
    color: color,
    blurRadius: subtleBlur,
    offset: Offset(0, subtleOffset),
  );

  static BoxShadow raised(Color color, {bool focused = false}) => BoxShadow(
    color: color,
    blurRadius: focused ? focusedBlur : raisedBlur,
    offset: Offset(0, focused ? focusedOffset : raisedOffset),
  );

  static BoxShadow overlay(Color color) => BoxShadow(
    color: color,
    blurRadius: overlayBlur,
    offset: Offset(0, overlayOffset),
  );
}

/// Üretim hareketi: hızlı 120 / standart 220 / bilinçli 400 ms.
///
/// Zamanlayıcı, debounce ve nabız gibi iş mantığı süreleri bu aileye girmez;
/// yalnızca kullanıcı etkileşimine tepki veren geçişler tokendan gelir.
abstract final class MemoriaMotion {
  static const Duration quick = Duration(milliseconds: 120);
  static const Duration standard = Duration(milliseconds: 220);
  static const Duration deliberate = Duration(milliseconds: 400);

  /// FAB overshoot'u hariç tüm UI geçişlerinin tek curve'ü.
  static const Curve curve = Curves.easeOutCubic;
}
