import 'package:material_ui/material_ui.dart';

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
  static const double cardRadius = 28;
  static const double cardBorderWidth = 1;
  static const double cardMaxHeight = 650;
  static const double cardHeightFraction = .75;
  static const double yearLabelMinHeight = 22;
  static const double yearTopInset = 5;
  static const double bottomYearGap = 2.5;
  static const double bottomYearBandExtra = 8;
  static const double headerTopPadding = navTopOffset + navButton + 16;
  static const double headerHorizontalPadding = 20;
  static const double headerBottomPadding = 14;
  static const double headerGap = 8;
  static const double entryListTopPadding = 8;
  static const double entryListHorizontalPadding = 20;
  static const double entryListBottomPadding = 72;
  static const double entryGap = 10;
  static const double entryPlainGap = 14;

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
  static const double dayHintTextGap = 1;
  static const double dayHintArrowSize = 24;
  static const double dayHintArrowClusterWidth = dayHintArrowSize;

  // --- Üst navigasyon overlay'i --------------------------------------------
  static const double navButton = 44;
  static const double navButtonCompact = 40;
  static const double navRadius = 20;
  static const double navRadiusCompact = 18;
  static const double navIcon = 20;
  static const double navIconCompact = 17;
  static const double navInset = 16;
  static const double navGap = 9;
  static const double navTopOffset = 5;

  // --- "Bugüne dön" MorphFab ----------------------------------------------
  // Apple HIG / proje standardı: dokunma hedefi en az 44dp.
  static const double fabCollapsed = 44;
  static const double fabExpanded = 94;
  static const double fabHover = 90;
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
  static const double composerControlCompact = 42;
  static const double capsuleMinHeight = 46;
  static const double capsuleCompact = 42;
  static const double capsuleRadius = 23;
  static const double capsuleImageRadius = 24;
  static const double capsuleLeadingPadding = 18;
  static const double capsuleTrailingPadding = 14;
  static const double composerAttachmentGap = 6;
  static const double composerMaxHeight = 165;
  static const double composerMinHeight = 45;
  static const double composerViewportReserve = 360;

  // --- PIN / kilit ekranı --------------------------------------------------
  static const double pinDot = 14;
  static const double pinDotBorder = 2;
  static const double pinKey = 68;
  static const double pinKeyRadius = 34;
  static const double pinKeypadGapHorizontal = 24;
  static const double pinKeypadGapVertical = 16;
  static const double pinCardMaxWidth = 340;
  static const double pinOverlayBlur = 25;

  // --- Modal / takvim / zaman tüneli --------------------------------------
  static const double modalRadius = 24;
  static const double modalRadiusCompact = 20;
  static const double modalMaxWidth = 420;
  static const double modalPadding = 16;
  static const double modalClose = 44;
  static const double modalCloseHit = 48;
  static const double modalScrimBlur = 6;
  static const double calendarCell = 44;
  static const double calendarDayCircle = 34;

  // --- Süreler -------------------------------------------------------------
  static const Duration pageSlide = Duration(milliseconds: 400);
  static const Duration cardTransition = Duration(milliseconds: 400);
  static const Duration cardOpacity = Duration(milliseconds: 300);
  static const Duration themeTransition = Duration(milliseconds: 350);
  static const Duration navFade = Duration(milliseconds: 380);
  static const Duration ghostTransition = Duration(milliseconds: 250);
  static const Duration dayGhostTransition = Duration(milliseconds: 360);
  static const Duration yearPulse = Duration(milliseconds: 1400);
  static const Duration timeWarp = Duration(milliseconds: 460);

  /// Tek ok çifti için yumuşak nefes döngüsü (gürültülü 4'lü nabız yerine).
  static const Duration dayHintPulse = Duration(milliseconds: 2600);
  static const Duration modalIn = Duration(milliseconds: 350);
  static const Duration modalOut = Duration(milliseconds: 250);
  static const Duration entryIn = Duration(milliseconds: 450);
  static const Duration toastIn = Duration(milliseconds: 300);
  static const Duration toastDuration = Duration(milliseconds: 2800);
  static const Duration weekGlow = Duration(milliseconds: 350);
  static const Duration memoryReveal = Duration(milliseconds: 2800);
  static const Duration successPop = Duration(milliseconds: 420);
  static const Duration fabPopIn = Duration(milliseconds: 320);
  static const Duration fabPulse = Duration(milliseconds: 2200);
  static const Duration fabMorphDuration = Duration(milliseconds: 420);
  static const Duration fabCollapseDelay = Duration(milliseconds: 2200);
  static const Duration diceRoll = Duration(milliseconds: 600);
  static const Duration pinShake = Duration(milliseconds: 500);

  // --- Paylaşılan yüzey ölçüleri -------------------------------------------
  /// Toast ve hata bildirimi aynı genişlikte ve aynı yükseklikte hizalanır.
  static const double noticeMaxWidth = 360;
  static const double noticeWidthFraction = .88;
  static const double noticeBottomInset = 92;
  static const double reviewDialogMaxWidth = 360;
  static const double backupDialogMaxWidth = 380;
  static const double minimumTouchTarget = 44;
  static const double entryMenuWidth = 148;
  static const double entryMenuDot = 22;
  static const double entryMenuRowHeight = 44;
  static const double sheetMaxHeightFraction = .86;

  // --- Diğer ---------------------------------------------------------------
  static const double restScale = .92;
  static const double restOpacity = .28;
  static const double restBlur = 4;
  static const double dragMinScale = .85;
  static const double dragMaxBlur = 8;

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
