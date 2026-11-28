import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import 'app_type.dart';
import 'design_tokens.dart';
import 'memoria_geometry.dart';
import 'theme_accents.dart';
import 'theme_extras.dart';

/// Yayınlanan v120 (18.11.2026 AAB) paletini temel alan tema belirteçleri.
/// Okuma yüzeyleri ve gezinme renkleri Flutter arayüzü için dengelenmiştir.
///
/// Web tarafındaki `J(theme, a)` çağrıları `rgba(accent, a)` üretir; burada
/// [_rgba] aynı sonucu verir. `cardBlur` yalnızca `glass` temasında sıfırdan
/// farklıdır — diğer temalarda web `cardBlur: none` kullanır.
class ThemeTokens {
  const ThemeTokens({
    required this.id,
    required this.label,
    required this.appBg,
    required this.cardBg,
    required this.cardBorder,
    required this.cardShadow,
    required this.dateText,
    required this.dayText,
    required this.entryBg,
    required this.entryText,
    required this.entryTime,
    required this.inputBubbleBg,
    required this.sendBg,
    required this.modalBg,
    required this.highlight,
    required this.navBorder,
    required this.secondaryText,
    required this.isDark,
    // v120 shipping: odak/modal/girdi durumları için ek token'lar.
    required this.cardBgFocus,
    required this.cardBorderFocus,
    required this.cardShadowFocus,
    required this.entryBorder,
    required this.emptyText,
    required this.danger,
    required this.inputPlaceholder,
    required this.inputFocusBg,
    required this.inputFocusBorder,
    required this.yearLabel,
    required this.accentSoft,
    required this.accentBorder,
    required this.cardBlur,
    required this.modalBlur,
    this.appBgGradient,
    required this.phoneBg,
    required this.phoneBorder,
    this.caret,
    this.navigationIcon,
  });

  final String id;
  final String label;
  final Color appBg;
  final List<Color>? appBgGradient;
  final Color cardBg;
  final Color cardBgFocus;
  final Color cardBorder;
  final Color cardBorderFocus;
  final Color cardShadow;
  final Color cardShadowFocus;
  final double cardBlur;
  final Color dateText;
  final Color dayText;
  final Color entryBg;
  final Color entryBorder;
  final Color entryText;
  final Color entryTime;
  final Color emptyText;
  final Color inputBubbleBg;
  final Color inputPlaceholder;
  final Color inputFocusBg;
  final Color inputFocusBorder;
  final Color sendBg;
  final Color modalBg;
  final double modalBlur;
  final Color highlight;
  final Color accentSoft;
  final Color accentBorder;
  final Color navBorder;
  final Color secondaryText;
  final Color yearLabel;
  final Color danger;
  final Color? caret;
  final Color? navigationIcon;
  final Color phoneBg;
  final Color phoneBorder;
  final bool isDark;

  bool get hasGradient => appBgGradient != null && appBgGradient!.isNotEmpty;

  /// A26 — status/navigation çubukları her kabukta aynı token'dan beslenir.
  /// iOS `statusBarBrightness` ters çevrilmiş okunur; Material `iconBrightness`
  /// ise doğrudan temanın karanlığını kullanır.
  SystemUiOverlayStyle get systemUiOverlayStyle => SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: appBg,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: isDark
        ? Brightness.light
        : Brightness.dark,
  );

  /// Odaklanmış kartın web'deki `cardBgFocus` değeri.
  Color cardBackground(bool focused) => focused ? cardBgFocus : cardBg;

  Color cardOutline(bool focused) => focused ? cardBorderFocus : cardBorder;

  Color cardElevation(bool focused) => focused ? cardShadowFocus : cardShadow;

  Color get noteBackground =>
      id == 'blossom' ? const Color(0xFFF8D8E8) : entryBg;

  /// Dolgu üstündeki metin/ikon rengi (WCAG AA/AAA uyumlu).
  Color get accentOnFilled => ThemeAccents.accessibleAccentFill(id).color;

  /// Yüzey üstündeki metin/ikon için erişilebilir vurgu rengi.
  Color get accentOnSurface => foreground;

  /// Kontroller (switch, buton sınırı vb.) için varsayılan sınır rengi (kontrast >= 3).
  Color get controlBorder =>
      isDark ? const Color(0x4DFFFFFF) : const Color(0x470A0814);

  /// Klavye / odak halkası rengi.
  Color get focusRing => focusOutline;

  /// Web `themeAccents.js`: `edge` yalnızca glass temasında ayrıdır.
  Color get accentEdge => id == 'glass' ? const Color(_glassEdge) : highlight;

  /// Web `q(theme)` → `foreground || color`.
  Color get foreground => switch (id) {
    'glass' => const Color(0xFF8A6229),
    'blossom' => const Color(0xFFA32A60),
    _ => highlight,
  };

  /// Web `controlTheme.js`: `navigationBackground = mix(accent, cardBgFocus, .08)`.
  Color get navButtonBg => _mix(highlight, cardBgFocus, .08);

  Color get navButtonHoverBg => _mix(highlight, cardBgFocus, .13);

  Color get navButtonActiveBg => _mix(highlight, cardBgFocus, .20);

  /// Üst gezinme düğmelerinin kontrol yüzeyi.
  ///
  /// Gün kartındaki "bugüne dön" FAB'ı dolgusuz olduğu için bu yüzeyi kullanmaz.
  ///
  /// Değer mevcut nav yüzeyi karışımıyla birebir aynıdır; tema özel istisna yok.
  Color get controlSurface =>
      Color.lerp(cardBgFocus, navButtonBg, .48) ?? cardBgFocus;

  Color get navButtonBorder => accentEdge.withValues(alpha: .36);

  Color get navButtonHoverBorder => accentEdge.withValues(alpha: .46);

  Color get navButtonActiveBorder => accentEdge.withValues(alpha: .63);

  /// Klavye odağı göstergesi — M3'te en az 3:1 kontrast gerekir.
  ///
  /// sage'in açık vurgusu korunur. blossom'da zemin üzerinde 2.8:1 kalan
  /// accent yerine okunabilir ikincil ton kullanılır; koyu temalarda vurgu
  /// zaten yüksek kontrastlıdır.
  Color get focusOutline => switch (id) {
    'sage' => _mix(highlight, const Color(0xFFFFFFFF), .7),
    'blossom' => const Color(0xFF90415F),
    _ => isDark ? highlight : foreground,
  };

  /// Tema belirteçlerinden tam bir Material 3 şeması üretir.
  ///
  /// Web'deki yalnızca birkaç renk değil, tüm etkileşim yüzeyleri (buton,
  /// anahtar, alan, ilerleme, dialog, sheet) aynı aksandan türetilir. Böylece
  /// standart Material widget'ları uygulamanın geri kalanıyla aynı dili
  /// konuşur; `accessibleAccentFill` kontrastı garanti eder.
  ThemeData toThemeData() {
    final Brightness brightness = isDark ? Brightness.dark : Brightness.light;
    // Dolu yüzeyler düz `highlight` değil, accessibleAccentFill'in AA-safe
    // ucunu kullanır. Glass'ta d highlight 4.04:1 kalıyordu; start 7.81:1.
    final AccessibleAccentFill accentFill = ThemeAccents.accessibleAccentFill(
      id,
    );
    final Color onAccent = id == 'blossom' ? Colors.white : accentFill.color;
    final Color filledBg = id == 'blossom' ? sendBg : accentFill.start;
    // `fromSeed` yalnızca M3 bileşenlerinin (switch, slider, snackbar) ton
    // ailesini üretir; görsel kimlik yukarıdaki token'lardan gelir. Kaldırılırsa
    // Material bileşenleri temanın v120 paleti dışına çıkar; bu yüzden korunur.
    final ColorScheme scheme =
        ColorScheme.fromSeed(
          seedColor: highlight,
          brightness: brightness,
        ).copyWith(
          primary: filledBg,
          onPrimary: onAccent,
          // primaryContainer opak bir ton olmalı; %12 alpha yalnızca state
          // layer'dır ve M3 bileşenlerinde kap rengi olarak okunmaz.
          primaryContainer: id == 'blossom'
              ? const Color(0xFFFBE2EA)
              : isDark
              ? _mix(highlight, cardBgFocus, .22)
              : _mix(highlight, const Color(0xFFFFFFFF), .18),
          onPrimaryContainer: entryText,
          secondary: filledBg,
          onSecondary: onAccent,
          secondaryContainer: accentSoft,
          onSecondaryContainer: entryText,
          // M3'te tertiary, primary'den ayrı bir destekleyici renktir.
          tertiary: id == 'blossom' ? const Color(0xFFB55446) : foreground,
          onTertiary: id == 'blossom' ? Colors.white : onAccent,
          surface: cardBg,
          onSurface: entryText,
          onSurfaceVariant: secondaryText,
          surfaceContainerLowest: cardBgFocus,
          surfaceContainerLow: cardBg,
          surfaceContainer: cardBg,
          surfaceContainerHigh: cardBgFocus,
          surfaceContainerHighest: cardBgFocus,
          outline: navBorder,
          outlineVariant: cardBorder,
          error: danger,
          onError: brightness == Brightness.dark
              ? const Color(0xFF1A0B08)
              : Colors.white,
          errorContainer: danger.withValues(alpha: .12),
          onErrorContainer: danger,
          shadow: cardShadow,
          scrim: appBg,
        );

    final BorderRadius controlRadius = BorderRadius.circular(
      MemoriaGeometry.modalRadiusCompact * .7,
    );
    final ButtonStyle filledStyle = ButtonStyle(
      minimumSize: WidgetStateProperty.all(
        const Size(88, MemoriaGeometry.minimumTouchTarget),
      ),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(borderRadius: controlRadius),
      ),
      padding: WidgetStateProperty.all(
        const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      ),
      backgroundColor: WidgetStateProperty.resolveWith<Color>(
        (Set<WidgetState> states) =>
            states.contains(WidgetState.disabled) ? accentSoft : filledBg,
      ),
      foregroundColor: WidgetStateProperty.resolveWith<Color>(
        (Set<WidgetState> states) =>
            states.contains(WidgetState.disabled) ? secondaryText : onAccent,
      ),
      overlayColor: WidgetStateProperty.all(onAccent.withValues(alpha: .12)),
      elevation: WidgetStateProperty.resolveWith<double>(
        (Set<WidgetState> states) =>
            states.contains(WidgetState.pressed) ? 0 : 1,
      ),
      shadowColor: WidgetStateProperty.all(cardShadowFocus),
      textStyle: WidgetStateProperty.all(
        _outfit(color: onAccent, weight: 600, scale: AppType.label),
      ),
    );
    final ButtonStyle outlinedStyle = ButtonStyle(
      minimumSize: WidgetStateProperty.all(
        const Size(88, MemoriaGeometry.minimumTouchTarget),
      ),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(borderRadius: controlRadius),
      ),
      side: WidgetStateProperty.all(BorderSide(color: accentBorder)),
      foregroundColor: WidgetStateProperty.all(foreground),
      overlayColor: WidgetStateProperty.all(accentSoft),
      padding: WidgetStateProperty.all(
        const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      ),
      textStyle: WidgetStateProperty.all(
        _outfit(color: foreground, weight: 600, scale: AppType.label),
      ),
    );
    final ButtonStyle textStyle = ButtonStyle(
      minimumSize: WidgetStateProperty.all(
        const Size(88, MemoriaGeometry.minimumTouchTarget),
      ),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(borderRadius: controlRadius),
      ),
      foregroundColor: WidgetStateProperty.all(foreground),
      overlayColor: WidgetStateProperty.all(accentSoft),
      padding: WidgetStateProperty.all(
        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      textStyle: WidgetStateProperty.all(
        _outfit(color: foreground, weight: 600, scale: AppType.label),
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: appBg,
      canvasColor: cardBg,
      colorScheme: scheme,
      cardColor: cardBg,
      dividerColor: navBorder,
      hintColor: inputPlaceholder,
      hoverColor: accentSoft,
      focusColor: focusOutline.withValues(alpha: isDark ? .42 : .55),
      // Vite `reset.css:2-8` + `AppViewport.jsx:30`: Outfit Variable,
      // font-weight 100–900. pubspec'te font 9 ağırlıkla kayıtlı olduğu için
      // `fontWeight` tek başına doğru wght eksenini seçer. `fontVariations`
      // BURAYA KONMAMALI: DefaultTextStyle'ın sabit wght=400 varyasyonu
      // child stillerinde fontWeight'u görsel olarak geçersiz kılar.
      // Varsayılan Material stilleri AppType ölçeğine bağlıdır; widget'lar
      // yalnızca özel durumlarda kendi TextStyle'larıyla geçersiz kılar.
      textTheme: TextTheme(
        displayLarge: _outfit(
          color: dateText,
          weight: 800,
          scale: AppType.display,
        ),
        displayMedium: _outfit(
          color: dateText,
          weight: 800,
          scale: AppType.display,
        ),
        displaySmall: _outfit(
          color: dateText,
          weight: 700,
          scale: AppType.display,
        ),
        headlineLarge: _outfit(
          color: dateText,
          weight: 700,
          scale: AppType.display,
        ),
        headlineMedium: _outfit(
          color: dateText,
          weight: 700,
          scale: AppType.title,
        ),
        headlineSmall: _outfit(
          color: dateText,
          weight: 600,
          scale: AppType.title,
        ),
        titleLarge: _outfit(color: dateText, weight: 600, scale: AppType.title),
        titleMedium: _outfit(
          color: dateText,
          weight: 600,
          scale: AppType.heading,
        ),
        titleSmall: _outfit(
          color: dateText,
          weight: 600,
          scale: AppType.heading,
        ),
        bodyLarge: _outfit(color: entryText, weight: 400, scale: AppType.body),
        bodyMedium: _outfit(color: entryText, weight: 400, scale: AppType.body),
        bodySmall: _outfit(
          color: secondaryText,
          weight: 400,
          scale: AppType.caption,
        ),
        labelLarge: _outfit(
          color: entryText,
          weight: 600,
          scale: AppType.label,
        ),
        labelMedium: _outfit(
          color: secondaryText,
          weight: 600,
          scale: AppType.label,
        ),
        labelSmall: _outfit(
          color: secondaryText,
          weight: 500,
          scale: AppType.caption,
        ),
      ),
      fontFamily: 'Outfit',
      elevatedButtonTheme: ElevatedButtonThemeData(style: filledStyle),
      filledButtonTheme: FilledButtonThemeData(style: filledStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(style: outlinedStyle),
      textButtonTheme: TextButtonThemeData(style: textStyle),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStateProperty.all(
            const Size.square(MemoriaGeometry.minimumTouchTarget),
          ),
          foregroundColor: WidgetStateProperty.all(foreground),
          overlayColor: WidgetStateProperty.all(accentSoft),
          shape: WidgetStateProperty.all(const CircleBorder()),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: filledBg,
        foregroundColor: onAccent,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MemoriaGeometry.fabRadius),
          side: BorderSide(color: accentBorder),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) =>
              states.contains(WidgetState.selected) ? onAccent : cardBgFocus,
        ),
        trackColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) =>
              states.contains(WidgetState.selected) ? highlight : navBorder,
        ),
        trackOutlineColor: WidgetStateProperty.all(cardBorder),
        overlayColor: WidgetStateProperty.all(accentSoft),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) =>
              states.contains(WidgetState.selected) ? highlight : cardBgFocus,
        ),
        checkColor: WidgetStateProperty.all(onAccent),
        side: BorderSide(color: navBorder),
        shape: RoundedRectangleBorder(borderRadius: controlRadius),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) =>
              states.contains(WidgetState.selected) ? highlight : navBorder,
        ),
        overlayColor: WidgetStateProperty.all(accentSoft),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFocusBg,
        hintStyle: _outfit(
          color: inputPlaceholder,
          weight: 400,
        ).copyWith(fontSize: 14),
        labelStyle: _outfit(color: secondaryText, weight: 500),
        floatingLabelStyle: _outfit(color: highlight, weight: 600),
        errorStyle: _outfit(color: danger, weight: 500).copyWith(fontSize: 12),
        helperStyle: _outfit(
          color: secondaryText,
          weight: 400,
        ).copyWith(fontSize: 12),
        prefixIconColor: secondaryText,
        suffixIconColor: secondaryText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: _fieldBorder(cardBorder),
        enabledBorder: _fieldBorder(cardBorder),
        focusedBorder: _fieldBorder(accentBorder, width: 1.4),
        errorBorder: _fieldBorder(danger),
        focusedErrorBorder: _fieldBorder(danger, width: 1.4),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: highlight,
        linearTrackColor: accentSoft,
        circularTrackColor: accentSoft,
        linearMinHeight: 3,
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MemoriaRadius.card),
          side: BorderSide(color: cardBorder),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: modalBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MemoriaRadius.modal),
          side: BorderSide(color: extras.modalBorder),
        ),
        titleTextStyle: _outfit(
          color: dateText,
          weight: 700,
        ).copyWith(fontSize: 20),
        contentTextStyle: _outfit(
          color: secondaryText,
          weight: 400,
        ).copyWith(fontSize: 14),
        actionsPadding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: modalBg,
        modalBackgroundColor: modalBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: true,
        dragHandleColor: navBorder,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(MemoriaGeometry.modalRadius),
          ),
        ),
        constraints: const BoxConstraints(maxHeight: 720),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: cardBgFocus,
        contentTextStyle: _outfit(color: entryText, weight: 500),
        // Vurgu dolgusu açık zeminlerde 3:1 altında kalır; foreground
        // tüm temalarda AA kontrast sağlar (blossom ~4.9:1).
        actionTextColor: foreground,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: controlRadius),
        elevation: 4,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: highlight,
        textColor: entryText,
        titleTextStyle: _outfit(
          color: entryText,
          weight: 600,
        ).copyWith(fontSize: 14),
        subtitleTextStyle: _outfit(
          color: secondaryText,
          weight: 400,
        ).copyWith(fontSize: 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: controlRadius),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: caret ?? highlight,
        selectionColor: accentSoft,
        selectionHandleColor: highlight,
      ),
      dividerTheme: DividerThemeData(color: navBorder, space: 1, thickness: 1),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: cardBgFocus,
          borderRadius: controlRadius,
          border: Border.all(color: accentBorder),
        ),
        textStyle: _outfit(
          color: entryText,
          weight: 500,
        ).copyWith(fontSize: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: appBg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: foreground,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: _outfit(
          color: dateText,
          weight: 600,
        ).copyWith(fontSize: 17),
        iconTheme: IconThemeData(color: foreground, size: 22),
      ),
    );
  }

  OutlineInputBorder _fieldBorder(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          MemoriaGeometry.modalRadiusCompact * .6,
        ),
        borderSide: BorderSide(color: color, width: width),
      );
}

/// Outfit için merkezi metin stili.
///
/// `fontVariations` bilinçli olarak kullanılmaz: pubspec'te aynı değişken font
/// 100–900 arası 9 ağırlıkla kayıtlıdır, dolayısıyla `fontWeight` wght
/// eksenini zaten seçer. Burada `fontVariations` verilirse DefaultTextStyle
/// üzerinden kalıtılır ve child stillerindeki w600/w700 görsel olarak w400'e
/// düşer (Flutter 3.50 + Outfit-Variable.ttf ile ölçüldü). Ara ağırlıklar
/// (örn. timeline 450/480) yalnızca ilgili TextStyle'da açıkça verilir.
TextStyle _outfit({
  required Color color,
  required int weight,
  TextStyle? scale,
}) {
  final TextStyle base = TextStyle(
    fontFamily: 'Outfit',
    color: color,
    fontWeight: switch (weight) {
      100 => FontWeight.w100,
      200 => FontWeight.w200,
      300 => FontWeight.w300,
      400 => FontWeight.w400,
      500 => FontWeight.w500,
      600 => FontWeight.w600,
      700 => FontWeight.w700,
      800 => FontWeight.w800,
      _ => FontWeight.w900,
    },
  );
  if (scale == null) return base;
  // AppType boyut/height/tracking değerleri tek doğruluk kaynağıdır;
  // fontWeight çağrı yerindeki vurgu derecesini korur.
  return base.copyWith(
    fontSize: scale.fontSize,
    height: scale.height,
    letterSpacing: scale.letterSpacing,
  );
}

Color _rgba(int rgb, double alpha) =>
    Color.fromRGBO((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF, alpha);

/// Webbundle `Fr(a, b, t)` karışımının opak renkler için karşılığı:
/// sonuç = `a * t + b * (1 - t)`.
Color _mix(Color a, Color b, double t) => Color.fromRGBO(
  _mixChannel(
    (a.r * 255.0).round().clamp(0, 255).toInt(),
    (b.r * 255.0).round().clamp(0, 255).toInt(),
    t,
  ),
  _mixChannel(
    (a.g * 255.0).round().clamp(0, 255).toInt(),
    (b.g * 255.0).round().clamp(0, 255).toInt(),
    t,
  ),
  _mixChannel(
    (a.b * 255.0).round().clamp(0, 255).toInt(),
    (b.b * 255.0).round().clamp(0, 255).toInt(),
    t,
  ),
  1,
);

int _mixChannel(int a, int b, double t) =>
    (a * t + b * (1 - t)).round().clamp(0, 255).toInt();

// Web `Lr` sözlüğündeki accent/strong/edge değerleri.
const int _lightAccent = 0xFF6D50AD;
const int _dimAccent = 0xFFC8AFFF;
const int _midnightAccent = 0xFFFFC850;
const int _glassAccent = 0xFF946B31;
const int _glassEdge = 0xFFB88A45;
const int _sageAccent = 0xFFA8B99F;
const int _blossomAccent = 0xFFE85D88;

abstract final class AppThemes {
  /// sage — koyu yeşil "adaçayı" teması (IAP anahtarı: `forest`).
  static final ThemeTokens sage = ThemeTokens(
    id: 'sage',
    label: 'Adaçayı',
    appBg: const Color(0xFF131B15),
    cardBg: const Color(0xFF1D2B23),
    cardBgFocus: const Color(0xFF24372D),
    cardBorder: const Color(0xFF35473C),
    cardBorderFocus: const Color(0xFF41564A),
    cardShadow: const Color(0x59050C08),
    cardShadowFocus: const Color(0x47000000),
    cardBlur: 0,
    dateText: const Color(0xFFEAF5EC),
    dayText: _rgba(_sageAccent, .82),
    entryBg: const Color(0xFF304538),
    entryBorder: const Color(0xFF465D4D),
    entryText: const Color(0xFFEAF5EC),
    entryTime: const Color(0xFF95B59E),
    emptyText: const Color(0xFF95B59E),
    inputBubbleBg: const Color(0xFF293F30),
    inputPlaceholder: const Color(0xFFA4C5AD),
    inputFocusBg: const Color(0xFF304B39),
    inputFocusBorder: _rgba(_sageAccent, .55),
    sendBg: const Color(0xFF6E8C6A),
    modalBg: const Color(0xFF22342B),
    navigationIcon: const Color(0xFFCCDCD0),
    modalBlur: 30,
    highlight: const Color(_sageAccent),
    accentSoft: _rgba(_sageAccent, .12),
    accentBorder: _rgba(_sageAccent, .46),
    navBorder: _rgba(_sageAccent, .24),
    secondaryText: const Color(0xFFA3C2B0),
    yearLabel: _rgba(_sageAccent, .68),
    danger: const Color(0xFFE48271),
    caret: _rgba(_sageAccent, .9),
    phoneBg: const Color(0xFF131B15),
    phoneBorder: _rgba(_sageAccent, .2),
    isDark: true,
  );

  /// light — düz `#eeedf3` arka plan; gradyan YOK.
  static final ThemeTokens light = ThemeTokens(
    id: 'light',
    label: 'Açık',
    appBg: const Color(0xFFEEEDF3),
    cardBg: const Color(0xFFF7F6FA),
    cardBgFocus: const Color(0xFFFCFBFE),
    cardBorder: const Color(0xFFDCD8E6),
    cardBorderFocus: const Color(0xFFDCD8E6),
    cardShadow: const Color(0x0A413264),
    cardShadowFocus: const Color(0x14413264),
    cardBlur: 0,
    dateText: _rgba(0x1E143C, .9),
    dayText: _rgba(0x503C8C, .85),
    entryBg: const Color(0xFFF3F0F7),
    entryBorder: const Color(0xFFE4DEEC),
    entryText: _rgba(0x0A0814, .98),
    entryTime: const Color(0xFF71687E),
    emptyText: const Color(0xFF71687E),
    inputBubbleBg: const Color(0xFFFFFFFF),
    inputPlaceholder: const Color(0xFF786D86),
    inputFocusBg: const Color(0xFFFFFFFF),
    inputFocusBorder: _rgba(_lightAccent, .46),
    sendBg: const Color(_lightAccent),
    modalBg: const Color(0xFFFCFBFE),
    navigationIcon: const Color(0xFF544B65),
    modalBlur: 30,
    highlight: const Color(_lightAccent),
    accentSoft: _rgba(_lightAccent, .12),
    accentBorder: _rgba(_lightAccent, .34),
    navBorder: _rgba(_lightAccent, .3),
    secondaryText: const Color(0xFF6E657D),
    yearLabel: _rgba(0x503C8C, .82),
    danger: const Color(0xFFA93226),
    phoneBg: const Color(0xFFEEEDF3),
    phoneBorder: const Color(0xBFFFFFFF),
    isDark: false,
  );

  static final ThemeTokens dim = ThemeTokens(
    id: 'dim',
    label: 'Loş',
    appBg: const Color(0xFF211E2A),
    cardBg: const Color(0xFF2C2738),
    cardBgFocus: const Color(0xFF382F46),
    cardBorder: const Color(0xFF453C54),
    cardBorderFocus: const Color(0xFF514760),
    cardShadow: const Color(0x1F0A0812),
    cardShadowFocus: const Color(0x380A0812),
    cardBlur: 0,
    dateText: const Color(0xEBFFFFFF),
    dayText: const Color(0x8CFFFFFF),
    entryBg: const Color(0xFF443A53),
    entryBorder: const Color(0xFF574B66),
    entryText: const Color(0xFFF0EDF5),
    entryTime: const Color(0xFFB9B1C7),
    emptyText: const Color(0xFFB9B1C7),
    inputBubbleBg: const Color(0xFF40394E),
    inputPlaceholder: const Color(0xFFBCB4C9),
    inputFocusBg: const Color(0xFF484058),
    inputFocusBorder: _rgba(_dimAccent, .5),
    sendBg: const Color(_dimAccent),
    modalBg: const Color(0xFF30283D),
    navigationIcon: const Color(0xFFDBD0E5),
    modalBlur: 30,
    highlight: const Color(_dimAccent),
    accentSoft: _rgba(_dimAccent, .12),
    accentBorder: _rgba(_dimAccent, .34),
    navBorder: _rgba(_dimAccent, .28),
    secondaryText: const Color(0xFFBDB5CA),
    yearLabel: const Color(0x8CFFFFFF),
    danger: const Color(0xFFF08A7E),
    caret: const Color(0xFFFFFFFF),
    phoneBg: const Color(0xFF211E2A),
    phoneBorder: const Color(0x1FFFFFFF),
    isDark: true,
  );

  /// Varsayılan tema. Vurgu `#ffc850` altındır (mor değil).
  static final ThemeTokens midnight = ThemeTokens(
    id: 'midnight',
    label: 'Gece Yarısı',
    appBg: const Color(0xFF18181D),
    cardBg: const Color(0xFF23242A),
    cardBgFocus: const Color(0xFF2A2B33),
    cardBorder: const Color(0xFF363741),
    cardBorderFocus: const Color(0xFF3D3E48),
    cardShadow: const Color(0x29000000),
    cardShadowFocus: const Color(0x3D000000),
    cardBlur: 0,
    dateText: const Color(0xF2FFFFFF),
    dayText: _rgba(_midnightAccent, .8),
    entryBg: const Color(0xFF33343E),
    entryBorder: const Color(0xFF41424E),
    entryText: const Color(0xFFEEEFF2),
    entryTime: const Color(0xFFA5A5AF),
    emptyText: const Color(0xFFA5A5AF),
    inputBubbleBg: const Color(0xFF34353C),
    inputPlaceholder: const Color(0xFFBCBCC6),
    inputFocusBg: const Color(0xFF3B3C44),
    inputFocusBorder: _rgba(_midnightAccent, .55),
    sendBg: const Color(_midnightAccent),
    modalBg: const Color(0xFF25262E),
    navigationIcon: const Color(0xFFD2CFDA),
    modalBlur: 30,
    highlight: const Color(_midnightAccent),
    accentSoft: _rgba(_midnightAccent, .12),
    accentBorder: _rgba(_midnightAccent, .34),
    navBorder: _rgba(_midnightAccent, .24),
    secondaryText: const Color(0xFFC0BBC8),
    yearLabel: _rgba(_midnightAccent, .60),
    danger: const Color(0xFFF5998C),
    phoneBg: const Color(0xFF18181D),
    phoneBorder: const Color(0x26FFFFFF),
    isDark: true,
  );

  /// Tek gradyanlı tema; `cardBlur: blur(16px)` yalnızca bunda var.
  static final ThemeTokens glass = ThemeTokens(
    id: 'glass',
    label: 'Buzlu Cam',
    appBg: const Color(0xFFF6F1E7),
    appBgGradient: const <Color>[
      Color(0xFFEEE7DA),
      Color(0xFFF6F1E7),
      Color(0xFFECE4D6),
    ],
    cardBg: _rgba(0xF8F2E5, .64),
    cardBgFocus: _rgba(0xFAF5E9, .82),
    cardBorder: _rgba(_glassEdge, .20),
    cardBorderFocus: _rgba(_glassEdge, .28),
    cardShadow: const Color(0x0D4B371C),
    cardShadowFocus: const Color(0x1A4B371C),
    cardBlur: 16,
    dateText: _rgba(0x272118, .96),
    dayText: _rgba(0x5B4C36, .85),
    entryBg: const Color(0xFFFFFBF0),
    entryBorder: const Color(0xFFE6DAC4),
    entryText: _rgba(0x231E17, .98),
    entryTime: const Color(0xFF796548),
    emptyText: const Color(0xFF796548),
    inputBubbleBg: _rgba(0xFFFBF1, .88),
    inputPlaceholder: const Color(0xFF796548),
    inputFocusBg: const Color(0xFFFFFDF7),
    inputFocusBorder: _rgba(_glassEdge, .34),
    sendBg: const Color(_glassEdge),
    modalBg: const Color(0xFFFAF5EA),
    navigationIcon: const Color(0xFF6A553A),
    modalBlur: 32,
    highlight: const Color(_glassAccent),
    accentSoft: _rgba(_glassAccent, .12),
    accentBorder: _rgba(_glassAccent, .34),
    navBorder: _rgba(_glassAccent, .28),
    secondaryText: const Color(0xFF6D604D),
    yearLabel: _rgba(0x5B4C36, .84),
    danger: const Color(0xFFA8442F),
    caret: _rgba(0x272118, .95),
    phoneBg: _rgba(0xFAF6EC, .56),
    phoneBorder: _rgba(0xFFFCF2, .95),
    isDark: false,
  );

  /// blossom — pembe "sakura" teması (IAP SKU: `theme_sakura`).
  ///
  /// Açık gül yüzeyleri, koyu mürdüm metin ve frambuaz etkileşim rengi.
  static final ThemeTokens blossom = ThemeTokens(
    id: 'blossom',
    label: 'Sakura',
    appBg: const Color(0xFFFFF8F5),
    cardBg: const Color(0xFFFFF1F8),
    cardBgFocus: const Color(0xFFFCE6F0),
    cardBorder: const Color(0xFFE9C5DB),
    cardBorderFocus: const Color(0xFFDAA3C2),
    cardShadow: _rgba(_blossomAccent, .08),
    cardShadowFocus: _rgba(_blossomAccent, .18),
    cardBlur: 0,
    dateText: const Color(0xFF432138),
    dayText: const Color(0xFF783754),
    entryBg: const Color(0xFFFBE0ED),
    entryBorder: const Color(0xFFE7BCD2),
    entryText: const Color(0xFF432138),
    entryTime: const Color(0xFF783754),
    emptyText: const Color(0xFF783754),
    inputBubbleBg: const Color(0xFFFFEDF6),
    inputPlaceholder: const Color(0xFF783754),
    inputFocusBg: const Color(0xFFFFF0F8),
    inputFocusBorder: const Color(0xFFA32A60),
    sendBg: const Color(0xFFB82B67),
    modalBg: const Color(0xFFFCE6F0),
    navigationIcon: const Color(0xFFA32A60),
    modalBlur: 30,
    highlight: const Color(_blossomAccent),
    accentSoft: _rgba(_blossomAccent, .16),
    accentBorder: _rgba(_blossomAccent, .42),
    navBorder: _rgba(_blossomAccent, .3),
    secondaryText: const Color(0xFF783754),
    yearLabel: _rgba(0x5A3C4B, .80),
    danger: const Color(0xFFB3261E),
    caret: const Color(0xFFA32A60),
    phoneBg: const Color(0xFFFFF8F5),
    phoneBorder: _rgba(_blossomAccent, .18),
    isDark: false,
  );

  /// Web'deki `Kr` anahtar sırası: sage → light → dim → midnight → glass → blossom.
  static final List<ThemeTokens> all = <ThemeTokens>[
    sage,
    light,
    dim,
    midnight,
    glass,
    blossom,
  ];

  static ThemeTokens byId(String id) {
    for (final ThemeTokens theme in all) {
      if (theme.id == id) return theme;
    }
    return midnight;
  }
}
