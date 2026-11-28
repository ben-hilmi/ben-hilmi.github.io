import 'package:material_ui/material_ui.dart';

import 'design_tokens.dart';

/// Yayınlanan v120 (18.11.2026 AAB) `index-C9dYWbyD.css` + inline stillerinin
///Flutter karşılığı olan tek doğruluk kaynağı.
///
/// Değerler `JournalDayStage.jsx`, `DayCard.jsx`, `DayCardHeader.jsx`,
/// `DayEntryList.jsx`, `AppNavigationBar.jsx`, `MorphFab.jsx`, `InputBar.jsx`,
/// `modalLayout.js` ve `layers.js` dosyalarından birebir alınmıştır.
abstract final class MemoriaGeometry {
  // --- Gün kartı -----------------------------------------------------------
  static const double cardMaxWidth = 380;
  static const double cardWidthFraction = .90;
  static const double cardRadius = MemoriaRadius.card;
  static const double cardBorderWidth = 1;
  static const double cardMaxHeight = 650;
  static const double cardHeightFraction = .75;
  static const double headerTopPadding = navTopOffset + navButton + 16;
  static const double headerHorizontalPadding = 20;
  static const double headerBottomPadding = 14;
  static const double headerGap = 8;
  static const double entryListTopPadding = 8;
  static const double entryListHorizontalPadding = 20;
  static const double entryGap = 10;

  // --- Gün kartı kaydırma ipucu ---------------------------------------------
  // Vite `.day-swipe-preview-hint` / `.day-swipe-hint-*`.
  static const double dayHintBottom = 47; // --year-indicator-height(22) + 25
  static const double dayHintInsetExtra = 12;
  static const double dayHintColumnGapMin = 8;
  static const double dayHintColumnGapMax = 16;
  static const double dayHintColumnGapVw = .03;
  static const double dayHintFontSizeMin = 10;
  static const double dayHintFontSizeMax = 12;
  static const double dayHintFontSizeVw = .029;
  static const double dayHintDirectionGap = 4;
  static const double dayHintArrowSize = 24;
  static const double dayHintArrowClusterWidth = dayHintArrowSize;

  // --- Üst navigasyon overlay'i --------------------------------------------
  static const double navButton = 44;
  static const double navButtonCompact = 40;
  static const double navRadius = MemoriaRadius.control;
  static const double navRadiusCompact = 18;
  static const double navIcon = 20;
  static const double navIconCompact = 17;
  static const double navInset = 16;
  static const double navTopOffset = 5;

  // --- "Bugüne dön" MorphFab ----------------------------------------------
  // Apple HIG / proje standardı: dokunma hedefi en az 44dp.
  static const double fabCollapsed = 44;
  static const double fabExpanded = 94;
  static const double fabRight = 15;
  static const double fabBottomGap = 8;
  static const double fabHeight = 44;
  static const double fabRadius = 22;
  static const double fabBorderWidth = 1.2;
  static const double fabTextLeftPadding = 10;
  static const double fabTextRightPadding = 11;
  static const double fabTextGap = 6;
  static const double fabTextMaxWidth = 56;
  static const Cubic fabMorphCurve = Cubic(0.34, 1.56, 0.64, 1);

  // --- Composer ------------------------------------------------------------
  static const double composerHorizontalPadding = 12;
  static const double composerTopPadding = 3;
  static const double composerBottomGap = 7;
  static const double composerControl = 48;
  static const double capsuleRadius = 23;
  static const double composerAttachmentGap = 6;
  static const double composerMaxHeight = 165;
  static const double composerMinHeight = 45;
  static const double composerViewportReserve = 360;

  // --- PIN / kilit ekranı --------------------------------------------------
  static const double pinDot = 14;
  static const double pinDotBorder = 2;
  static const double pinKey = 68;
  static const double pinKeypadGapHorizontal = 24;
  static const double pinKeypadGapVertical = 16;
  static const double pinCardMaxWidth = 340;

  // --- Modal / takvim / zaman tüneli --------------------------------------
  static const double modalRadius = MemoriaRadius.modal;
  static const double modalRadiusCompact = 20;
  static const double modalMaxWidth = 420;
  static const double modalPadding = 16;
  static const double modalCloseHit = 48;
  static const double modalScrimBlur = 6;
  static const double calendarCell = 44;

  // --- Süreler -------------------------------------------------------------
  static const Duration cardTransition = MemoriaMotion.deliberate;
  static const Duration cardOpacity = MemoriaMotion.standard;
  static const Duration themeTransition = MemoriaMotion.deliberate;
  static const Duration ghostTransition = MemoriaMotion.standard;

  /// Tek ok çifti için yumuşak nefes döngüsü (gürültülü 4'lü nabız yerine).
  static const Duration dayHintPulse = Duration(milliseconds: 2600);
  static const Duration modalIn = MemoriaMotion.standard;
  static const Duration toastIn = MemoriaMotion.standard;
  static const Duration memoryReveal = Duration(milliseconds: 2800);
  static const Duration successPop = Duration(milliseconds: 420);
  static const Duration fabMorphDuration = Duration(milliseconds: 420);
  static const Duration fabCollapseDelay = Duration(milliseconds: 2200);
  static const Duration pinShake = Duration(milliseconds: 500);

  // --- Hayalet gün/yıl göstergeleri (premium katman, 25.11.2026) ----------
  /// Tarih/yıl değişiminde odometre gibi yuvarlanma süresi.
  static const Duration ghostRoll = Duration(milliseconds: 320);

  /// Stagger oranı (0..1): gelecek/sağ gösterge yuvarlanmaya ne zaman başlar.
  static const double ghostRollLag = .18;

  /// Yuvarlanma sırasında içeriğin kaydığı mesafe (px).
  static const double ghostRollSlide = 12;

  /// Kenar fade maskesinin dış kenarda tam saydamlaştığı pay (0..1).
  static const double ghostFadeOuter = .30;

  /// Sürükleme vurgusunun hayalet sayıya taşıdığı `t.highlight` oranı.
  static const double ghostDragTint = .75;

  /// Sürükleme vurgusundaki glow blur yarıçapı (px).
  static const double ghostDragGlow = 12;

  /// Kompakt hayalet gün etiketinin (hafta günü / ay) yazı boyutu.
  static const double ghostCompactLabelSize = 11;

  /// Pasif hayalet gün rakamının focus-dışı blur yarıçapı (px).
  ///
  /// Sürükleme `highlight` değeri 0→1 iken blur aynı oranda 0'a iner.
  static const double ghostPassiveBlur = 1.3;

  /// Hayalet yıl caption'ının yazı boyutu (px, textScaler ile ölçeklenir).
  static const double ghostYearCaptionSize = 11;

  /// Pasif hayalet yıl rakamının yazı boyutu (px).
  ///
  /// Eski 18 px'ten daha sakin okunur; bant yüksekliği (22 px) değişmez.
  static const double ghostYearFontSize = 15;

  /// Hayalet yılı üst/alt header yönünde dışa kaydırma (px, §9.3).
  ///
  /// Kazanılan iç boşluk aynı miktarda kart uzantısına aktarılır; bant
  /// yüksekliği ve 44 dp hit alanı değişmez.
  static const double ghostYearHeaderShift = 3;

  /// Kazanılan yıl boşluğunun kart uzantısına çarpanı (§9.3).
  ///
  /// `1.5`, mevcut payın yarısı kadar daha büyütme demektir.
  static const double ghostYearCardExtensionRatio = 0.75;

  /// Caption'ın görünmeye başladığı / tam opak olduğu dikey mesafe (px).
  /// Büyümeden önce görünür (`ghostYearGrowthStart` değerinden küçük).
  static const double ghostYearCaptionStart = 12;
  static const double ghostYearCaptionFull = 36;

  /// Yıl + caption'ın birlikte büyümeye başladığı / tam büyüdüğü mesafe (px).
  static const double ghostYearGrowthStart = 24;
  static const double ghostYearGrowthFull = 72;

  /// Sürüklemede yıl + caption'ın azami büyüme oranı (1 + bu değer).
  static const double ghostYearDragScale = .25;

  // --- Paylaşılan yüzey ölçüleri -------------------------------------------
  /// Toast ve hata bildirimi aynı genişlikte ve aynı yükseklikte hizalanır.
  static const double noticeMaxWidth = 360;
  static const double noticeWidthFraction = .88;
  static const double noticeBottomInset = 92;
  static const double reviewDialogMaxWidth = 360;
  static const double backupDialogMaxWidth = 380;
  static const double minimumTouchTarget = 44;

  /// Gölge ve odak ölçeği: aynı derinlik her yerde aynı blur/offset çiftini
  /// kullanır. Değerler mevcut v120 görünümünden birebir alınmıştır; yalnızca
  /// tekrar eden sayısal literal'lar tek kaynağa bağlanır.
  static const double shadowBlurXs = 8;
  static const double shadowBlurSm = MemoriaElevation.subtleBlur;
  static const double shadowBlurMd = MemoriaElevation.raisedBlur;
  static const double shadowBlurLg = MemoriaElevation.focusedBlur;
  static const double shadowBlurDialog = MemoriaElevation.overlayBlur;
  static const double shadowOffsetSm = MemoriaElevation.subtleOffset;
  static const double shadowOffsetMd = MemoriaElevation.raisedOffset;
  static const double shadowOffsetLg = MemoriaElevation.focusedOffset;
  static const double shadowOffsetDialog = MemoriaElevation.overlayOffset;
  static const double focusBorderWidth = 1.2;

  static const double entryMenuWidth = 148;
  static const double entryMenuDot = 22;
  static const double entryMenuRowHeight = 44;
  static const double sheetMaxHeightFraction = .86;

  /// 360px altı veya yatay + 520px altı ekranlarda kompakt kontroller.
  static bool isCompact(Size size) {
    final bool landscape = size.width > size.height;
    return size.width <= 360 || (landscape && size.height <= 520);
  }

  /// Web `min(380px, 90vw)` ifadesinin Flutter karşılığı.
  static double cardWidth(double viewportWidth) =>
      cardMaxWidth < viewportWidth * cardWidthFraction
      ? cardMaxWidth
      : viewportWidth * cardWidthFraction;

  /// Web `min(650px, 75vh)` ifadesinin Flutter karşılığı.
  static double cardMaxHeightFor(double viewportHeight) =>
      cardMaxHeight < viewportHeight * cardHeightFraction
      ? cardMaxHeight
      : viewportHeight * cardHeightFraction;

  /// Web `min(165, max(45, viewportHeight - 360))` ifadesinin karşılığı.
  static double composerMaxHeightFor(double viewportHeight) {
    final double available = viewportHeight - composerViewportReserve;
    final double lower = available < composerMinHeight
        ? composerMinHeight
        : available;
    return composerMaxHeight < lower ? composerMaxHeight : lower;
  }
}
