import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/semantic_colors.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_locale.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/date_labels.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';

// Yalnızca bu dosyada kullanılan, geometri token'larından türetilen yarıçaplar.
const double _radiusXs = MemoriaGeometry.modalRadiusCompact * .3; // 6
const double _radiusSm = MemoriaGeometry.modalRadiusCompact * .5; // 10
const double _radiusMd = MemoriaGeometry.modalRadiusCompact * .6; // 12
const double _radiusLg = MemoriaGeometry.modalRadiusCompact * .8; // 16

/// AppStrings'e yeni anahtar eklemeden, yalnızca rehber için özel erişilebilirlik
/// etiketi üretir (önceden yanlışlıkla "Ayarlar" kullanılıyordu).
String _onboardingBarrierLabel(AppStrings strings) =>
    '${strings.onboardingStart} · ${strings.onboardingStep(1, 4)}';

/// Vite `OnboardingModal.jsx` + `createOnboardingSlides.jsx` karşılığı.
///
/// 4 slaytlık ilk-kurulum rehberi: adım rozeti + "Atla", slayta özel görsel,
/// başlık/açıklama, vurgu kutusu (4. slaytta ilham çipleri) ve alt nokta/geri/
/// ileri düğmeleri. Tam ekran, `blur(14px)` scrim.
///
/// Dönüş: 4. slaytta bir ilham çipine dokunulursa doldurulacak metin; aksi
/// hâlde `null`. Çağıran taraf `memoria_onboarded_v8` ve ipucu anahtarını yazar.
Future<String?> showOnboardingModal({
  required BuildContext context,
  required ThemeTokens tokens,
  required AppStrings strings,
  bool isReopened = false,
}) {
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: false,
    barrierLabel: _onboardingBarrierLabel(strings),
    barrierColor: Colors.transparent,
    transitionDuration: motionDuration(context, MemoriaGeometry.modalIn),
    transitionBuilder:
        (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child,
        ) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: motionCurve(context, smoothOutCurve),
          );
          return FadeTransition(opacity: curved, child: child);
        },
    pageBuilder:
        (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) {
          return OnboardingModal(
            tokens: tokens,
            strings: strings,
            isReopened: isReopened,
          );
        },
  );
}

class OnboardingModal extends StatefulWidget {
  const OnboardingModal({
    super.key,
    required this.tokens,
    required this.strings,
    this.isReopened = false,
  });

  final ThemeTokens tokens;
  final AppStrings strings;
  final bool isReopened;

  @override
  State<OnboardingModal> createState() => _OnboardingModalState();
}

class _OnboardingModalState extends State<OnboardingModal> {
  static const int _totalSlides = 4;
  int _slide = 0;

  /// Slayt geçişinin yönü: ileri (+) veya geri (-).
  int _direction = 1;
  double _touchStartX = 0;

  _OnboardingStyle get _s => _OnboardingStyle(widget.tokens);

  void _finish([String? promptText]) {
    Navigator.of(context).pop(promptText);
  }

  void _skip() {
    MemoriaFeedback.selection();
    _finish();
  }

  void _next() {
    MemoriaFeedback.selection();
    if (_slide < _totalSlides - 1) {
      _direction = 1;
      setState(() => _slide++);
    } else {
      _finish(widget.isReopened ? null : '');
    }
  }

  void _back() {
    if (_slide > 0) {
      MemoriaFeedback.selection();
      _direction = -1;
      setState(() => _slide--);
    }
  }

  void _goToSlide(int index) {
    if (index == _slide) return;
    MemoriaFeedback.selection();
    _direction = index > _slide ? 1 : -1;
    setState(() => _slide = index);
  }

  void _onTouchStart(DragStartDetails d) => _touchStartX = d.globalPosition.dx;

  void _onTouchEnd(DragEndDetails d) {
    final double diff = _touchStartX - d.globalPosition.dx;
    if (diff > 45) {
      _next();
    } else if (diff < -45) {
      _back();
    }
  }

  @override
  Widget build(BuildContext context) {
    final _OnboardingStyle s = _s;
    final AppStrings str = widget.strings;
    final List<({String title, String desc, String badge1, String badge2})>
    slides = str.onboardingSlides;
    final ({String title, String desc, String badge1, String badge2}) slide =
        slides[_slide];

    return Material(
      color: Colors.transparent,
      child: BackdropFilter(
        // Tüm modal scrim'leri aynı blur token'ını kullanır.
        filter: ImageFilter.blur(
          sigmaX: MemoriaGeometry.modalScrimBlur,
          sigmaY: MemoriaGeometry.modalScrimBlur,
        ),
        child: ColoredBox(
          color: s.scrim,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              // Vite `OnboardingModal.jsx`: kaplama `overflowY: auto` +
              // `alignItems: center`. İçerik kısaysa dikey ortalanır, uzunsa
              // kaydırılır; böylece küçük ekranlarda taşma olmaz.
              final double minH = math.max(0, c.maxHeight - 32);
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 16,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minH),
                  child: Center(
                    child: GestureDetector(
                      onHorizontalDragStart: _onTouchStart,
                      onHorizontalDragEnd: _onTouchEnd,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: MemoriaGeometry.modalMaxWidth + 20,
                        ),
                        child: AnimatedContainer(
                          duration: motionDuration(
                            context,
                            MemoriaGeometry.cardOpacity,
                          ),
                          curve: motionCurve(context, smoothOutCurve),
                          padding: EdgeInsets.fromLTRB(
                            MemoriaGeometry.modalPadding + 8,
                            _slide == 0 ? 20 : 24,
                            MemoriaGeometry.modalPadding + 8,
                            _slide == 0 ? 18 : 22,
                          ),
                          decoration: BoxDecoration(
                            color: s.cardBg,
                            borderRadius: BorderRadius.circular(
                              MemoriaGeometry.modalRadius,
                            ),
                            border: Border.all(color: s.cardBorder),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: s.cardShadow,
                                blurRadius: s.isDark ? 60 : 50,
                                offset: const Offset(0, 25),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              _header(s, str),
                              const SizedBox(height: 12),
                              AnimatedSwitcher(
                                duration: motionDuration(
                                  context,
                                  MemoriaGeometry.cardOpacity,
                                ),
                                switchInCurve: motionCurve(
                                  context,
                                  smoothOutCurve,
                                ),
                                switchOutCurve: motionCurve(
                                  context,
                                  Curves.easeIn,
                                ),
                                transitionBuilder:
                                    (
                                      Widget child,
                                      Animation<double> animation,
                                    ) {
                                      return FadeTransition(
                                        opacity: animation,
                                        child: SlideTransition(
                                          position: Tween<Offset>(
                                            begin: Offset(_direction * .05, 0),
                                            end: Offset.zero,
                                          ).animate(animation),
                                          child: child,
                                        ),
                                      );
                                    },
                                child: Column(
                                  key: ValueKey<int>(_slide),
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    Semantics(
                                      excludeSemantics: true,
                                      child: _hero(s, _slide),
                                    ),
                                    const SizedBox(height: 12),
                                    _titleBlock(s, slide),
                                    const SizedBox(height: 12),
                                    if (_slide == _totalSlides - 1)
                                      _inspirationBox(s, str)
                                    else
                                      _highlightsBox(s, slide),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              _footer(s, str),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header(_OnboardingStyle s, AppStrings str) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: s.badgeBg,
            borderRadius: BorderRadius.circular(_radiusMd),
            border: Border.all(color: s.badgeBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.auto_awesome, size: 14, color: s.badgeColor),
              const SizedBox(width: 6),
              Text(
                str.onboardingStep(_slide + 1, _totalSlides),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: s.badgeColor,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          key: const Key('onboarding_skip'),
          onPressed: _skip,
          style: TextButton.styleFrom(
            minimumSize: const Size(0, MemoriaGeometry.minimumTouchTarget),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: s.skipBtnBg,
            foregroundColor: s.skipBtnColor,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_radiusSm),
              side: BorderSide(color: s.skipBtnBorder),
            ),
          ),
          child: Text(
            str.onboardingSkip,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _titleBlock(
    _OnboardingStyle s,
    ({String title, String desc, String badge1, String badge2}) slide,
  ) {
    return Column(
      children: <Widget>[
        Text(
          slide.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: s.titleColor,
            letterSpacing: -0.3,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          slide.desc,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, height: 1.55, color: s.descColor),
        ),
      ],
    );
  }

  Widget _highlightsBox(
    _OnboardingStyle s,
    ({String title, String desc, String badge1, String badge2}) slide,
  ) {
    // Vite `createOnboardingSlides.jsx`: slayt başına vurgu ikonları.
    const List<IconData> slideIcons = <IconData>[
      Icons.work_outline,
      Icons.photo_camera_outlined,
      Icons.swap_horiz,
      Icons.swap_vert,
      Icons.search_rounded,
      Icons.casino_outlined,
      Icons.lock_outline,
      Icons.save_outlined,
    ];
    final List<IconData> pair = <IconData>[
      slideIcons[_slide * 2],
      slideIcons[_slide * 2 + 1],
    ];
    final List<({IconData icon, String text})> items =
        <({IconData icon, String text})>[
          (icon: pair[0], text: slide.badge1),
          (icon: pair[1], text: slide.badge2),
        ];
    final List<({IconData icon, String text})> shown = _slide == 0
        ? items.sublist(0, 1)
        : items;
    return Container(
      padding: EdgeInsets.fromLTRB(
        14,
        _slide == 0 ? 11 : 15,
        14,
        _slide == 0 ? 11 : 15,
      ),
      decoration: BoxDecoration(
        color: s.highlightsBg,
        borderRadius: BorderRadius.circular(_radiusLg),
        border: Border.all(color: s.highlightsBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final ({IconData icon, String text}) item in shown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 26,
                    child: Icon(item.icon, size: 17, color: s.badgeColor),
                  ),
                  Expanded(
                    child: Text(
                      _cleanBadgeText(item.text),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: s.highlightTextColor,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _inspirationBox(_OnboardingStyle s, AppStrings str) {
    final List<({String icon, String label, String text})> chips =
        str.onboardingPrompts;
    const List<IconData> chipIcons = <IconData>[
      Icons.work_outline,
      Icons.school_outlined,
      Icons.home_outlined,
      Icons.flight_takeoff_outlined,
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: s.highlightsBg,
        borderRadius: BorderRadius.circular(_radiusLg),
        border: Border.all(color: s.highlightsBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Vite `OnboardingModal.jsx:334` — `flexWrap: wrap`, dar ekranda
          // iki etiket alt alta kayar (taşma olmaz).
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.tips_and_updates_outlined,
                    size: 14,
                    color: s.badgeColor,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      str.onboardingInspirationTitle,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: s.badgeColor,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.lock_outline,
                    size: 12,
                    color: MemoriaSemanticColors.success(s.tokens.id),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      str.onboardingDemoOffline,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: MemoriaSemanticColors.success(s.tokens.id),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 4.2,
            children: <Widget>[
              for (int i = 0; i < chips.length; i++)
                _InspirationChip(
                  key: Key('onboarding_chip_${chips[i].label}'),
                  chip: chips[i],
                  icon: chipIcons[i % chipIcons.length],
                  s: s,
                  onTap: () {
                    MemoriaFeedback.selection();
                    _finish(chips[i].text);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _footer(_OnboardingStyle s, AppStrings str) {
    return Container(
      padding: const EdgeInsets.only(top: 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: s.divider)),
      ),
      // Vite `OnboardingModal.jsx:425` — `space-between`. Dar ekranda (test
      // fontu gibi geniş metriklerde) taşmak yerine alt satıra kayar.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (int i = 0; i < _totalSlides; i++)
                Semantics(
                  button: true,
                  selected: i == _slide,
                  label: str.onboardingStep(i + 1, _totalSlides),
                  child: SizedBox(
                    width: MemoriaGeometry.minimumTouchTarget,
                    height: MemoriaGeometry.minimumTouchTarget,
                    child: InkWell(
                      onTap: () => _goToSlide(i),
                      child: Center(
                        child: AnimatedContainer(
                          duration: motionDuration(
                            context,
                            MemoriaGeometry.cardOpacity,
                          ),
                          curve: motionCurve(context, smoothOutCurve),
                          width: i == _slide ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            gradient: i == _slide
                                ? ThemeAccents.accentGradient(widget.tokens.id)
                                : null,
                            color: i == _slide ? null : s.dotInactive,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (_slide > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TextButton(
                    key: const Key('onboarding_back'),
                    onPressed: _back,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(
                        0,
                        MemoriaGeometry.minimumTouchTarget,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: s.backBtnBg,
                      foregroundColor: s.backBtnColor,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 9,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(_radiusMd),
                        side: BorderSide(color: s.backBtnBorder),
                      ),
                    ),
                    child: Text(
                      str.onboardingBack,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              Flexible(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[s.ctaStart, s.ctaEnd],
                    ),
                    borderRadius: BorderRadius.circular(_radiusMd),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: ThemeAccents.accentAlpha(widget.tokens.id, .35),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: Semantics(
                      button: true,
                      label: _slide == _totalSlides - 1
                          ? (widget.isReopened
                                ? str.onboardingReturn
                                : str.onboardingSlide4Action)
                          : str.onboardingNext,
                      child: InkWell(
                        key: const Key('onboarding_next'),
                        onTap: _next,
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: MemoriaGeometry.minimumTouchTarget,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 9,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  _slide == _totalSlides - 1
                                      ? (widget.isReopened
                                            ? str.onboardingReturn
                                            : str.onboardingSlide4Action)
                                      : str.onboardingNext,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: s.ctaText,
                                  ),
                                ),
                              ),
                              if (_slide < _totalSlides - 1) ...<Widget>[
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.arrow_forward,
                                  size: 15,
                                  color: s.ctaText,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _hero(_OnboardingStyle s, int index) {
    switch (index) {
      case 0:
        return _StackedNotesHero(s: s, str: widget.strings);
      case 1:
        return _SwipeStageHero(s: s, str: widget.strings);
      case 2:
        return _SearchDiceHero(s: s, str: widget.strings);
      default:
        return _MemoryCardHero(s: s, str: widget.strings);
    }
  }
}

/// Vite `cleanBadgeText` — baştaki emojiyi vurgu metninden temizler.
String _cleanBadgeText(String text) {
  final RegExp leading = RegExp(
    r'^(?:[\u{1F300}-\u{1FAFF}\u{2190}-\u{21FF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}]+\s*)+',
    unicode: true,
  );
  return text.replaceFirst(leading, '').trim();
}

class _InspirationChip extends StatelessWidget {
  const _InspirationChip({
    super.key,
    required this.chip,
    required this.icon,
    required this.s,
    required this.onTap,
  });

  final ({String icon, String label, String text}) chip;
  final IconData icon;
  final _OnboardingStyle s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      // Test sözleşmesi: etiket tam olarak `onboardingPromptJobLabel`'a eşit.
      label: chip.label,
      child: SizedBox(
        height: MemoriaGeometry.minimumTouchTarget,
        child: Material(
          color: s.isDark
              ? ThemeAccents.accentAlpha(s.tokens.id, .08)
              : s.tokens.cardBg,
          borderRadius: BorderRadius.circular(_radiusMd),
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_radiusMd),
                border: Border.all(
                  color: s.isDark
                      ? s.highlightsBorder
                      : ThemeAccents.accentAlpha(s.tokens.id, .25),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Icon(icon, size: 15, color: s.badgeColor),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      chip.label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: s.highlightTextColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Vite `demoDate(year, month, day, withYear)` — kısa yerel tarih.
String _demoDate(
  String language,
  int year,
  int month,
  int day, {
  bool withYear = true,
}) {
  final String code = AppLocale.canonical(language);
  final String m = DateLabels.monthName(month, language);
  if (code == 'en') return withYear ? '$m $day, $year' : '$m $day';
  if (code == 'ja' || code == 'zh' || code == 'ko') {
    return withYear ? '$year.$month.$day' : '$month.$day';
  }
  return withYear ? '$day $m $year' : '$day $m';
}

/// Not kartı kabuğu (gradyan + kenarlık + gölge).
Widget _noteShell({
  required double radius,
  required EdgeInsets padding,
  required List<Color> gradient,
  required Color border,
  required List<BoxShadow> shadow,
  required Widget child,
}) {
  return Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradient,
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: border, width: 1.5),
      boxShadow: shadow,
    ),
    padding: padding,
    child: child,
  );
}

/// İkon + etiket + tarih satırı (üst/alt mini notlar).
Widget _noteRow({
  required IconData icon,
  required String label,
  required Color labelColor,
  required String date,
  required Color dateColor,
  required Color iconColor,
}) {
  return Row(
    children: <Widget>[
      Icon(icon, size: 13, color: iconColor),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: labelColor,
          ),
        ),
      ),
      const SizedBox(width: 6),
      Text(
        date,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: dateColor,
        ),
      ),
    ],
  );
}

/// Vite `createOnboardingSlides.jsx` slayt 1 — üç istiflenmiş not kartı.
class _StackedNotesHero extends StatelessWidget {
  const _StackedNotesHero({required this.s, required this.str});

  final _OnboardingStyle s;
  final AppStrings str;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 272),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              FractionallySizedBox(
                widthFactor: .92,
                child: _noteShell(
                  radius: _radiusMd,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  gradient: <Color>[s.demoVioletBg, s.demoVioletBg],
                  border: s.demoVioletBorder,
                  shadow: <BoxShadow>[
                    BoxShadow(
                      color: s.demoShadow,
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  child: _noteRow(
                    icon: Icons.school_outlined,
                    iconColor: s.badgeColor,
                    label: str.onboardingDemoGrad,
                    labelColor: s.highlightTextColor,
                    date: _demoDate(str.language, 2024, 5, 1),
                    dateColor: s.badgeColor,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(width: double.infinity, child: _mainNote()),
              const SizedBox(height: 8),
              FractionallySizedBox(
                widthFactor: .92,
                child: _noteShell(
                  radius: _radiusMd,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  gradient: <Color>[s.demoBlueBg, s.demoBlueBg],
                  border: s.demoBlueBorder,
                  shadow: <BoxShadow>[
                    BoxShadow(
                      color: s.demoShadow,
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  child: _noteRow(
                    icon: Icons.directions_car_outlined,
                    iconColor: s.badgeColor,
                    label: str.onboardingDemoCarGoal,
                    labelColor: s.highlightTextColor,
                    date: _demoDate(str.language, 2026, 5, 1),
                    dateColor: s.badgeColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mainNote() {
    return _noteShell(
      radius: _radiusLg,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      gradient: <Color>[s.cardBg, s.cardBg],
      border: MemoriaSemanticColors.warning(s.tokens.id),
      shadow: <BoxShadow>[
        BoxShadow(
          color: s.demoShadow,
          blurRadius: 30,
          offset: const Offset(0, 14),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: s.highlightsBg,
                  borderRadius: BorderRadius.circular(_radiusXs),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.schedule, size: 11, color: s.demoGold),
                    const SizedBox(width: 3),
                    Text(
                      '09:30',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: s.demoGold,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                _demoDate(str.language, 2025, 5, 1),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: s.demoGold,
                  letterSpacing: .2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Icon(Icons.work_outline, size: 13, color: s.badgeColor),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  str.onboardingDemoJob,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: s.highlightTextColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            str.onboardingDemoOffice,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: s.descColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Vite `createOnboardingSlides.jsx` slayt 2 — 3B kaydırma sahnesi.
class _SwipeStageHero extends StatelessWidget {
  const _SwipeStageHero({required this.s, required this.str});

  final _OnboardingStyle s;
  final AppStrings str;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: SizedBox(
          height: 168,
          child: Stack(
            children: <Widget>[
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Center(
                  child: _arrowPeek(
                    up: true,
                    text: _demoDate(str.language, 2024, 5, 1),
                  ),
                ),
              ),
              Positioned(
                top: 46,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    _sidePeek(
                      date: _demoDate(
                        str.language,
                        2025,
                        4,
                        30,
                        withYear: false,
                      ),
                      label: str.onboardingDemoYesterday,
                    ),
                    const SizedBox(width: 6),
                    _todayCard(),
                    const SizedBox(width: 6),
                    _sidePeek(
                      date: _demoDate(
                        str.language,
                        2025,
                        5,
                        2,
                        withYear: false,
                      ),
                      label: str.onboardingDemoTomorrow,
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Center(
                  child: _arrowPeek(
                    up: false,
                    text: _demoDate(str.language, 2026, 5, 1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _arrowPeek({required bool up, required String text}) {
    return Container(
      width: 176,
      height: 26,
      decoration: BoxDecoration(
        color: s.demoBlueBg,
        borderRadius: BorderRadius.circular(_radiusSm),
        border: Border.all(color: s.demoBlueBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            up ? Icons.arrow_upward : Icons.arrow_downward,
            size: 12,
            color: s.badgeColor,
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: s.badgeColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidePeek({required String date, required String label}) {
    return Container(
      width: 70,
      height: 54,
      decoration: BoxDecoration(
        color: s.demoBlueBg,
        borderRadius: BorderRadius.circular(_radiusMd),
        border: Border.all(color: s.demoBlueBorder),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            date,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: s.badgeColor,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: s.descColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _todayCard() {
    return Container(
      width: 132,
      height: 64,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[s.cardBg, s.tokens.cardBgFocus],
        ),
        borderRadius: BorderRadius.circular(_radiusMd),
        border: Border.all(color: s.demoBlueBorder, width: 1.5),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: s.demoShadow,
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            _demoDate(str.language, 2025, 5, 1, withYear: false),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: s.badgeColor,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${str.today} · 2025',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: s.descColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Vite `createOnboardingSlides.jsx` slayt 3 — arama çubuğu + zar.
class _SearchDiceHero extends StatelessWidget {
  const _SearchDiceHero({required this.s, required this.str});

  final _OnboardingStyle s;
  final AppStrings str;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 220,
        height: 96,
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 145,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  _searchBar(),
                  const SizedBox(height: 5),
                  _resultCard(),
                ],
              ),
            ),
            const Spacer(),
            _dice(),
          ],
        ),
      ),
    );
  }

  Widget _searchBar() {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: s.tokens.inputFocusBg,
        borderRadius: BorderRadius.circular(_radiusSm),
        border: Border.all(color: s.demoBlueBorder, width: 1.5),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: s.demoShadow,
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.search, size: 13, color: s.badgeColor),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              str.onboardingPromptJobLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: s.badgeColor,
              ),
            ),
          ),
          Text(
            '|',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: s.badgeColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard() {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[s.highlightsBg, s.tokens.cardBgFocus],
        ),
        borderRadius: BorderRadius.circular(_radiusSm),
        border: Border.all(color: s.demoBlueBorder),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: s.demoShadow,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.work_outline, size: 12, color: s.badgeColor),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              str.onboardingPromptJobLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: s.highlightTextColor,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  ThemeAccents.accentColor(s.tokens.id),
                  s.tokens.highlight,
                ],
              ),
              borderRadius: BorderRadius.circular(_radiusXs),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.flash_on, size: 10, color: s.ctaText),
                const SizedBox(width: 2),
                Text(
                  str.onboardingDemoGo,
                  style: TextStyle(
                    color: s.ctaText,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dice() {
    final AccessibleAccentFill fill = ThemeAccents.accessibleAccentFill(
      s.tokens.id,
    );
    return Container(
      width: 54,
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[fill.start, fill.end],
        ),
        borderRadius: BorderRadius.circular(_radiusLg),
        border: Border.all(color: s.tokens.accentBorder, width: 1.5),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: ThemeAccents.accentAlpha(s.tokens.id, .4),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Icon(Icons.casino_outlined, size: 28, color: fill.color),
    );
  }
}

/// Vite `createOnboardingSlides.jsx` slayt 4 — parlayan hafıza kartı.
class _MemoryCardHero extends StatelessWidget {
  const _MemoryCardHero({required this.s, required this.str});

  final _OnboardingStyle s;
  final AppStrings str;

  @override
  Widget build(BuildContext context) {
    final String theme = s.tokens.id;
    final AccessibleAccentFill fill = ThemeAccents.accessibleAccentFill(theme);
    return Center(
      child: SizedBox(
        width: 220,
        height: 96,
        child: Stack(
          children: <Widget>[
            Positioned(
              top: 2,
              left: 4,
              child: _floatTag(
                text: str.onboardingDemoFirst,
                icon: Icons.auto_awesome,
                bg: ThemeAccents.accentAlpha(theme, .25),
                border: ThemeAccents.accentAlpha(theme, .5),
                color: s.badgeColor,
              ),
            ),
            Positioned(
              bottom: 2,
              right: 4,
              child: _floatTag(
                text: str.onboardingDemoOffline,
                icon: Icons.lock_outline,
                bg: MemoriaSemanticColors.success(theme).withValues(alpha: .18),
                border: MemoriaSemanticColors.success(
                  theme,
                ).withValues(alpha: .45),
                color: MemoriaSemanticColors.success(theme),
              ),
            ),
            Center(
              child: Container(
                width: 178,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[s.cardBg, s.tokens.cardBgFocus],
                  ),
                  borderRadius: BorderRadius.circular(_radiusLg),
                  border: Border.all(
                    color: ThemeAccents.accentAlpha(theme, .5),
                    width: 1.5,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: ThemeAccents.accentAlpha(theme, .28),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          str.today,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: s.badgeColor,
                          ),
                        ),
                        const Spacer(),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: <Color>[fill.start, fill.end],
                              ),
                              borderRadius: BorderRadius.circular(_radiusXs),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.edit_outlined,
                                  size: 10,
                                  color: fill.color,
                                ),
                                const SizedBox(width: 2),
                                Flexible(
                                  child: Text(
                                    str.onboardingDemoFirst,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: fill.color,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        Icon(Icons.auto_awesome, size: 12, color: s.badgeColor),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            str.onboardingDemoQuestion,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: s.highlightTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        Icon(Icons.edit_outlined, size: 11, color: s.descColor),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            str.onboardingDemoHint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: s.descColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _floatTag({
    required String text,
    required IconData icon,
    required Color bg,
    required Color border,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(_radiusMd),
        border: Border.all(color: border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: s.demoShadow,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Text(
            text,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Vite `onboardingStyles(theme)`. Tüm renkler tema token'larından türetilir.
class _OnboardingStyle {
  _OnboardingStyle(this.tokens);

  final ThemeTokens tokens;

  bool get isDark => tokens.isDark;

  /// Tek scrim kaynağı: ortak modal kabuğuyla aynı token.
  Color get scrim => tokens.extras.modalOverlay;
  Color get cardBg => tokens.modalBg;
  Color get cardBorder => tokens.extras.modalBorder;
  Color get cardShadow => tokens.extras.modalShadow;

  Color get titleColor => tokens.extras.modalText;
  Color get descColor => tokens.extras.modalSubtext;
  Color get highlightTextColor => tokens.extras.modalText;

  Color get highlightsBg => tokens.accentSoft;
  Color get highlightsBorder => tokens.accentBorder;

  Color get badgeBg => ThemeAccents.accentAlpha(tokens.id, .12);
  Color get badgeColor => isDark ? tokens.highlight : tokens.accentStrong;
  Color get badgeBorder => ThemeAccents.accentAlpha(tokens.id, .35);

  Color get skipBtnBg => tokens.accentSoft;
  Color get skipBtnBorder => tokens.accentBorder;
  Color get skipBtnColor => tokens.foreground;

  Color get backBtnBg => tokens.accentSoft;
  Color get backBtnBorder => tokens.accentBorder;
  Color get backBtnColor => tokens.foreground;

  Color get divider => tokens.navBorder;

  /// 8px göstergeler için modalHandle (1.3–1.9:1) görünmez; AA-safe token.
  Color get dotInactive => tokens.secondaryText;

  AccessibleAccentFill get ctaFill =>
      ThemeAccents.accessibleAccentFill(tokens.id);
  Color get ctaStart => ctaFill.start;
  Color get ctaEnd => ctaFill.end;
  Color get ctaText => ctaFill.color;

  // Demo kartlarının dekoratif renkleri de tema aksanından gelir.
  Color get demoVioletBg =>
      ThemeAccents.accentAlpha(tokens.id, isDark ? .30 : .12);
  Color get demoVioletBorder => ThemeAccents.accentAlpha(tokens.id, .45);
  Color get demoBlueBg => tokens.accentSoft;
  Color get demoBlueBorder => tokens.accentBorder;
  Color get demoGold => MemoriaSemanticColors.warning(tokens.id);
  Color get demoShadow => tokens.cardShadow;
}

// Onboarding scrim/blur tek kaynağa bağlandı: extras.modalOverlay + modalScrimBlur.
