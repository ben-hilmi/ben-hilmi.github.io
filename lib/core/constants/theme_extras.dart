import 'package:material_ui/material_ui.dart';

import 'theme_tokens.dart';

/// Yayınlanan v120 bundle'ında `themes.js` içinde bulunan ancak Flutter
/// `ThemeTokens` sınıfında henüz taşınmamış yüzey token'ları.
///
/// Değerler `index-C9dYWbyD.js` / kaynak `themes.js` satır 5-375'ten birebir
/// alınmıştır. `ThemeTokens` ile aynı `id` üzerinden eşleşir; mevcut sınıfı
/// bozmadan `t.cardHeaderBorder` gibi kullanılabilir.
class ThemeExtras {
  const ThemeExtras({
    required this.cardHeaderBorder,
    required this.dotColor,
    required this.ghostNum,
    required this.ghostLabel,
    required this.inputText,
    required this.sendShadow,
    required this.rightBtnBg,
    required this.iconStroke,
    required this.modalOverlay,
    required this.modalBorder,
    required this.modalShadow,
    required this.modalText,
    required this.modalSubtext,
    required this.modalInputBg,
    required this.modalInputBorder,
    required this.modalInputText,
    required this.modalHandle,
    required this.timelineDate,
    required this.timelineCount,
    required this.timelineDateBg,
    required this.timelineDateBorder,
    required this.timelineDateNum,
    required this.timelineDateMon,
    required this.inputBorder,
    required this.blob1,
    required this.blob2,
    required this.blob3,
  });

  final Color cardHeaderBorder;
  final Color dotColor;
  final Color ghostNum;
  final Color ghostLabel;
  final Color inputText;
  final Color sendShadow;
  final Color rightBtnBg;
  final Color iconStroke;
  final Color modalOverlay;
  final Color modalBorder;
  final Color modalShadow;
  final Color modalText;
  final Color modalSubtext;
  final Color modalInputBg;
  final Color modalInputBorder;
  final Color modalInputText;
  final Color modalHandle;
  final Color timelineDate;
  final Color timelineCount;
  final Color timelineDateBg;
  final Color timelineDateBorder;
  final Color timelineDateNum;
  final Color timelineDateMon;
  final Color inputBorder;
  final BlobSpec? blob1;
  final BlobSpec? blob2;
  final BlobSpec? blob3;

  static ThemeExtras of(String id) => switch (id) {
    'sage' => sage,
    'light' => light,
    'dim' => dim,
    'glass' => glass,
    'blossom' => blossom,
    _ => midnight,
  };

  static const ThemeExtras sage = ThemeExtras(
    cardHeaderBorder: Color(0x1FA8B99F),
    dotColor: Color(0x66A8B99F),
    ghostNum: Color(0xCCEAF5EC),
    ghostLabel: Color(0xBFA8B99F),
    inputText: Color(0xFFEAF5EC),
    sendShadow: Color(0x733C5A40),
    rightBtnBg: Color(0x12FFFFFF),
    iconStroke: Color(0xB3A8B99F),
    modalOverlay: Color(0x99000000),
    modalBorder: Color(0x40A8B99F),
    modalShadow: Color(0x94050C08),
    modalText: Color(0xFFEAF5EC),
    modalSubtext: Color(0xBFA8B99F),
    modalInputBg: Color(0x14FFFFFF),
    modalInputBorder: Color(0x40A8B99F),
    modalInputText: Color(0xFFEAF5EC),
    modalHandle: Color(0x4DA8B99F),
    timelineDate: Color(0xFFEAF5EC),
    timelineCount: Color(0xBFA8B99F),
    timelineDateBg: Color(0x14FFFFFF),
    timelineDateBorder: Color(0x40A8B99F),
    timelineDateNum: Color(0xE6EAF5EC),
    timelineDateMon: Color(0x80A8B99F),
    inputBorder: Color(0x33A8B99F),
    blob1: null,
    blob2: null,
    blob3: null,
  );

  static const ThemeExtras light = ThemeExtras(
    cardHeaderBorder: Color(0x66FFFFFF),
    dotColor: Color(0x666D50AD),
    ghostNum: Color(0xEB231441),
    ghostLabel: Color(0xE05537A0),
    inputText: Color(0xF50A0814),
    sendShadow: Color(0x336D50AD),
    rightBtnBg: Color(0x80FFFFFF),
    iconStroke: Color(0xE0232046),
    modalOverlay: Color(0x401E143C),
    modalBorder: Color(0x2E6D50AD),
    modalShadow: Color(0x2E302656),
    modalText: Color(0xEB140A32),
    modalSubtext: Color(0xCC503C8C),
    modalInputBg: Color(0x0F6D50AD),
    modalInputBorder: Color(0x386D50AD),
    modalInputText: Color(0xEB140A32),
    modalHandle: Color(0x336D50AD),
    timelineDate: Color(0xD91E143C),
    timelineCount: Color(0xCC503C8C),
    timelineDateBg: Color(0x66FFFFFF),
    timelineDateBorder: Color(0xA6FFFFFF),
    timelineDateNum: Color(0xCC3C2878),
    timelineDateMon: Color(0x80503C8C),
    inputBorder: Color(0x336D50AD),
    blob1: null,
    blob2: null,
    blob3: null,
  );

  static const ThemeExtras dim = ThemeExtras(
    cardHeaderBorder: Color(0x14FFFFFF),
    dotColor: Color(0x4DFFFFFF),
    ghostNum: Color(0xB8FFFFFF),
    ghostLabel: Color(0xB3C8AFFF),
    inputText: Color(0xFFFFFFFF),
    sendShadow: Color(0x33C8AFFF),
    rightBtnBg: Color(0x12FFFFFF),
    iconStroke: Color(0x8CFFFFFF),
    modalOverlay: Color(0x99000000),
    modalBorder: Color(0x33C8AFFF),
    modalShadow: Color(0x9405030C),
    modalText: Color(0xEBFFFFFF),
    modalSubtext: Color(0xB3DCC3FF),
    modalInputBg: Color(0x14FFFFFF),
    modalInputBorder: Color(0x38DCA0FF),
    modalInputText: Color(0xEBFFFFFF),
    modalHandle: Color(0x40DCA0FF),
    timelineDate: Color(0xE6FFFFFF),
    timelineCount: Color(0xB3DCC3FF),
    timelineDateBg: Color(0x14FFFFFF),
    timelineDateBorder: Color(0x33DCA0FF),
    timelineDateNum: Color(0xCCFFFFFF),
    timelineDateMon: Color(0x66FFFFFF),
    inputBorder: Color(0x33DCD2EB),
    blob1: null,
    blob2: null,
    blob3: null,
  );

  static const ThemeExtras midnight = ThemeExtras(
    cardHeaderBorder: Color(0x0FFFFFFF),
    dotColor: Color(0x8CFFC850),
    ghostNum: Color(0xC7FFFFFF),
    ghostLabel: Color(0xCCFFC850),
    inputText: Color(0xFFFFFFFF),
    sendShadow: Color(0x33FFC850),
    rightBtnBg: Color(0x0AFFFFFF),
    iconStroke: Color(0xCCFFC850),
    modalOverlay: Color(0xB3050508),
    modalBorder: Color(0x2EFFFFFF),
    modalShadow: Color(0x9E000000),
    modalText: Color(0xF2FFFFFF),
    modalSubtext: Color(0x99FFC850),
    modalInputBg: Color(0x0AFFFFFF),
    modalInputBorder: Color(0x14FFFFFF),
    modalInputText: Color(0xE6FFFFFF),
    modalHandle: Color(0x33FFC850),
    timelineDate: Color(0xE6FFFFFF),
    timelineCount: Color(0x99FFC850),
    timelineDateBg: Color(0x08FFFFFF),
    timelineDateBorder: Color(0x0FFFFFFF),
    timelineDateNum: Color(0xE6FFFFFF),
    timelineDateMon: Color(0xB3FFC850),
    inputBorder: Color(0x33E1E1EB),
    blob1: null,
    blob2: null,
    blob3: BlobSpec(Offset(.6, .15), Color(0x26FFC850), .45),
  );

  static const ThemeExtras glass = ThemeExtras(
    cardHeaderBorder: Color(0xC7FFFCF2),
    dotColor: Color(0xAD5B4C36),
    ghostNum: Color(0xEB272118),
    ghostLabel: Color(0xE03D311F),
    inputText: Color(0xFA231E17),
    sendShadow: Color(0x33B88A45),
    rightBtnBg: Color(0x8FFF9BF1),
    iconStroke: Color(0xE6272118),
    modalOverlay: Color(0x59000000),
    modalBorder: Color(0x38B88A45),
    modalShadow: Color(0x2E453419),
    modalText: Color(0xFA272118),
    modalSubtext: Color(0xE05B4C36),
    modalInputBg: Color(0xADFFFCD8),
    modalInputBorder: Color(0xE0FFFDF6),
    modalInputText: Color(0xFA272118),
    modalHandle: Color(0x4D5B4C36),
    timelineDate: Color(0xFA272118),
    timelineCount: Color(0xC25B4C36),
    timelineDateBg: Color(0x8CFFFBF1),
    timelineDateBorder: Color(0xC7FFFDFE),
    timelineDateNum: Color(0xFA272118),
    timelineDateMon: Color(0xD16F532A),
    inputBorder: Color(0x3382643C),
    blob1: BlobSpec(Offset(.2, .3), Color(0x75FFF8E1), .55),
    blob2: BlobSpec(Offset(.8, .7), Color(0x33CDAE77), .50),
    blob3: null,
  );

  static const ThemeExtras blossom = ThemeExtras(
    cardHeaderBorder: Color(0x99FFFFFF),
    dotColor: Color(0x66E85D88),
    ghostNum: Color(0xE63D2635),
    ghostLabel: Color(0xFFAD3F64),
    inputText: Color(0xFA3D2635),
    sendShadow: Color(0x33E85D88),
    rightBtnBg: Color(0x99FFFFFF),
    iconStroke: Color(0xFFAD3F64),
    modalOverlay: Color(0x333D2635),
    modalBorder: Color(0x2EE85D88),
    modalShadow: Color(0x1F3D2635),
    modalText: Color(0xFF3D2635),
    modalSubtext: Color(0xD95A3C4B),
    modalInputBg: Color(0x1FE85D88),
    modalInputBorder: Color(0x38E85D88),
    modalInputText: Color(0xFF3D2635),
    modalHandle: Color(0x40E85D88),
    timelineDate: Color(0xE63D2635),
    timelineCount: Color(0x995A3C4B),
    timelineDateBg: Color(0x99FFFFFF),
    timelineDateBorder: Color(0xBFFFFFFF),
    timelineDateNum: Color(0xD95A3C4B),
    timelineDateMon: Color(0x995A3C4B),
    inputBorder: Color(0x33E85D88),
    blob1: BlobSpec(Offset(.2, .3), Color(0x24FFB6C1), .55),
    blob2: BlobSpec(Offset(.8, .7), Color(0x0FE85D88), .50),
    blob3: null,
  );
}

/// Temedan bağımsız, yalnızca tam ekran medya görüntüleyicide kullanılan
/// yüzey değerleri. Fotoğrafın çevresindeki koyu alan bilinçli olarak tema
/// vurgusundan bağımsızdır; böylece 6 temanın tamamında aynı odak sağlanır.
abstract final class AppSurfaces {
  static const Color lightboxScrim = Color(0xD1000000);
  static const Color lightboxGlassFill = Color(0x24FFFFFF);
  static const Color lightboxGlassBorder = Color(0x3DFFFFFF);
}

/// Vite `AnimatedBlobs.jsx:50-61` içindeki tek bir katman.
class BlobSpec {
  const BlobSpec(this.center, this.color, this.radiusFraction);

  /// Görsel alan içindeki yüzdesel merkez (0..1).
  final Offset center;
  final Color color;

  /// `transparent` bitiş yüzdesi (0..1).
  final double radiusFraction;
}

/// `yearIndicatorTheme.js:1-17` — geçmiş/gelecek yıl hayalet renkleri.
class YearIndicatorTokens {
  const YearIndicatorTokens({
    required this.past,
    required this.pastGlow,
    required this.future,
    required this.futureGlow,
  });

  final Color past;
  final Color pastGlow;
  final Color future;
  final Color futureGlow;

  static const YearIndicatorTokens sage = YearIndicatorTokens(
    past: Color(0xFF838C85),
    pastGlow: Color(0x24838C85),
    future: Color(0xFF95A78E),
    futureGlow: Color(0x3695A78E),
  );
  static const YearIndicatorTokens light = YearIndicatorTokens(
    // 22px/w600 yıl sayıları bilgi taşır: appBg üzerinde AA (≥4.5:1) hedefi.
    past: Color(0xFF6E657D),
    pastGlow: Color(0x22878299),
    future: Color(0xFF6F57A3),
    futureGlow: Color(0x368168B8),
  );
  static const YearIndicatorTokens dim = YearIndicatorTokens(
    past: Color(0xF4908E94),
    pastGlow: Color(0x22908E94),
    future: Color(0xFFB49DE6),
    futureGlow: Color(0x36B49DE6),
  );
  static const YearIndicatorTokens midnight = YearIndicatorTokens(
    past: Color(0xF98D8D90),
    pastGlow: Color(0x238D8D90),
    future: Color(0xFFE1B24C),
    futureGlow: Color(0x36E1B24C),
  );
  static const YearIndicatorTokens glass = YearIndicatorTokens(
    past: Color(0xE05B4C36),
    pastGlow: Color(0x1B716C62),
    future: Color(0xFF805C2A),
    futureGlow: Color(0x348E6E40),
  );
  static const YearIndicatorTokens blossom = YearIndicatorTokens(
    past: Color(0xFF7A6570),
    pastGlow: Color(0x249A8B91),
    future: Color(0xFFAD3F64),
    futureGlow: Color(0x36B85576),
  );

  static YearIndicatorTokens of(String id) => switch (id) {
    'sage' => sage,
    'light' => light,
    'dim' => dim,
    'glass' => glass,
    'blossom' => blossom,
    _ => midnight,
  };
}

/// `controlTheme.js:15-146` — gezinme / FAB / kapatma durum renkleri.
class ControlTokens {
  const ControlTokens({
    required this.navHoverColor,
    required this.navHoverShadow,
    required this.navActiveColor,
    required this.navActiveShadow,
    required this.fabHoverBorder,
    required this.fabHoverShadow,
    required this.closeActiveColor,
    required this.closeActiveBg,
    required this.closeActiveBorder,
    required this.closeActiveShadow,
    this.baseShadow,
  });

  final Color navHoverColor;
  final Color navHoverShadow;
  final Color navActiveColor;
  final Color navActiveShadow;
  final Color fabHoverBorder;
  final Color fabHoverShadow;
  final Color closeActiveColor;
  final Color closeActiveBg;
  final Color closeActiveBorder;
  final Color closeActiveShadow;
  final Color? baseShadow;

  static const ControlTokens light = ControlTokens(
    navHoverColor: Color(0xFF1A0F33),
    navHoverShadow: Color(0x243C2878),
    navActiveColor: Color(0xFF513783),
    navActiveShadow: Color(0x526D50AD),
    fabHoverBorder: Color(0xCC6D50AD),
    fabHoverShadow: Color(0x596D50AD),
    closeActiveColor: Color(0xFF513783),
    closeActiveBg: Color(0x386D50AD),
    closeActiveBorder: Color(0xE66D50AD),
    closeActiveShadow: Color(0x736D50AD),
    baseShadow: Color(0x176D50AD),
  );
  static const ControlTokens blossom = ControlTokens(
    navHoverColor: Color(0xFFAD3F64),
    navHoverShadow: Color(0x24E85D88),
    navActiveColor: Color(0xFFAD3F64),
    navActiveShadow: Color(0x52E85D88),
    fabHoverBorder: Color(0xCCE85D88),
    fabHoverShadow: Color(0x59E85D88),
    closeActiveColor: Color(0xFFAD3F64),
    closeActiveBg: Color(0x38E85D88),
    closeActiveBorder: Color(0xE6E85D88),
    closeActiveShadow: Color(0x73E85D88),
    baseShadow: Color(0x17E85D88),
  );
  static const ControlTokens sage = ControlTokens(
    navHoverColor: Color(0xFFEAF5EC),
    navHoverShadow: Color(0x59000000),
    navActiveColor: Color(0xFFA8B99F),
    navActiveShadow: Color(0x6BA8B99F),
    fabHoverBorder: Color(0xE6A8B99F),
    fabHoverShadow: Color(0x80A8B99F),
    closeActiveColor: Color(0xFFFFFFFF),
    closeActiveBg: Color(0x57A8B99F),
    closeActiveBorder: Color(0xF2A8B99F),
    closeActiveShadow: Color(0x99A8B99F),
  );
  static const ControlTokens dim = ControlTokens(
    navHoverColor: Color(0xFFF4EFFF),
    navHoverShadow: Color(0x59000000),
    navActiveColor: Color(0xFFC8AFFF),
    navActiveShadow: Color(0x6BC8AFFF),
    fabHoverBorder: Color(0xE6C8AFFF),
    fabHoverShadow: Color(0x80C8AFFF),
    closeActiveColor: Color(0xFFFFFFFF),
    closeActiveBg: Color(0x57C8AFFF),
    closeActiveBorder: Color(0xF2C8AFFF),
    closeActiveShadow: Color(0x99C8AFFF),
  );
  static const ControlTokens midnight = ControlTokens(
    navHoverColor: Color(0xFFFFDA85),
    navHoverShadow: Color(0x33FFC850),
    navActiveColor: Color(0xFFFFC850),
    navActiveShadow: Color(0x80FFC850),
    fabHoverBorder: Color(0xE6FFC850),
    fabHoverShadow: Color(0x80FFC850),
    closeActiveColor: Color(0xFFFFC850),
    closeActiveBg: Color(0x52FFC850),
    closeActiveBorder: Color(0xFFFFC850),
    closeActiveShadow: Color(0xB3FFC850),
  );
  static const ControlTokens glass = ControlTokens(
    navHoverColor: Color(0xFF493B25),
    navHoverShadow: Color(0x1A493B25),
    navActiveColor: Color(0xFF805C2A),
    navActiveShadow: Color(0x61B88A45),
    fabHoverBorder: Color(0xCCB88A45),
    fabHoverShadow: Color(0x52B88A45),
    closeActiveColor: Color(0xFF805C2A),
    closeActiveBg: Color(0x42B88A45),
    closeActiveBorder: Color(0xE6B88A45),
    closeActiveShadow: Color(0x73B88A45),
  );

  static ControlTokens of(String id) => switch (id) {
    'light' => light,
    'blossom' => blossom,
    'sage' => sage,
    'dim' => dim,
    'glass' => glass,
    _ => midnight,
  };
}

/// `themeChrome.js:10-38` — sistem çubuğu / status-bar eşlemesi.
class ThemeChrome {
  const ThemeChrome({
    required this.color,
    required this.backdrop,
    required this.darkIcons,
  });

  final Color color;
  final Color backdrop;
  final bool darkIcons;

  static const ThemeChrome sage = ThemeChrome(
    color: Color(0xFF131B15),
    backdrop: Color(0xFF131B15),
    darkIcons: false,
  );
  static const ThemeChrome light = ThemeChrome(
    color: Color(0xFFEEEDF3),
    backdrop: Color(0xFFE8EAF6),
    darkIcons: true,
  );
  static const ThemeChrome dim = ThemeChrome(
    color: Color(0xFF211E2A),
    backdrop: Color(0xFF191523),
    darkIcons: false,
  );
  static const ThemeChrome midnight = ThemeChrome(
    color: Color(0xFF18181D),
    backdrop: Color(0xFF121218),
    darkIcons: false,
  );
  static const ThemeChrome glass = ThemeChrome(
    color: Color(0xFFF6F1E7),
    backdrop: Color(0xFFF6F1E7),
    darkIcons: true,
  );
  static const ThemeChrome blossom = ThemeChrome(
    color: Color(0xFFFFF8F5),
    backdrop: Color(0xFFFFF8F5),
    darkIcons: true,
  );

  static ThemeChrome of(String id) => switch (id) {
    'sage' => sage,
    'light' => light,
    'dim' => dim,
    'glass' => glass,
    'blossom' => blossom,
    _ => midnight,
  };
}

/// `t.extras.*`, `t.year.*`, `t.controls.*`, `t.chrome` erişimini sağlar.
extension ThemeTokenExtras on ThemeTokens {
  ThemeExtras get extras => ThemeExtras.of(id);
  YearIndicatorTokens get year => YearIndicatorTokens.of(id);
  ControlTokens get controls => ControlTokens.of(id);
  ThemeChrome get chrome => ThemeChrome.of(id);

  Color get accentStrong => switch (id) {
    'light' => const Color(0xFF513783),
    'blossom' => const Color(0xFFC94A73),
    'sage' => const Color(0xFF5D7863),
    'dim' => const Color(0xFF9B72D3),
    'glass' => const Color(0xFF805C2A),
    _ => const Color(0xFFB87824),
  };

  /// Vite `sendSurface()` sonuçları (light/glass/blossom için sabitler).
  Color get sendSurface => switch (id) {
    'light' => const Color(0xFF8472A8),
    'glass' => const Color(0xF695764A),
    'blossom' => const Color(0xFFCE597F),
    _ => cardBgFocus,
  };
}
