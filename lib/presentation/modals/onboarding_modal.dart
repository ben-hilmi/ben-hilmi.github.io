import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/semantic_colors.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';
import 'onboarding_graphics.dart';
import 'onboarding_style.dart';

/// AppStrings'e yeni anahtar eklemeden, yalnızca rehber için özel erişilebilirlik
/// etiketi üretir.
String _onboardingBarrierLabel(AppStrings strings) =>
    '${strings.onboardingStart} · ${strings.onboardingStep(1, 4)}';

/// Vite `OnboardingModal.jsx` + `createOnboardingSlides.jsx` karşılığı.
///
/// 4 slaytlık ilk-kurulum rehberi: adım rozeti + "Atla", slayta özel görsel,
/// başlık/açıklama, vurgu kutusu (4. slaytta ilham çipleri) ve alt nokta/geri/
/// ileri düğmeleri. Tam ekran, `blur(14px)` scrim.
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

  OnboardingStyle get _s => OnboardingStyle(widget.tokens);

  void _finish([String? promptText]) {
    Navigator.of(context).pop(promptText);
  }

  void _skip() {
    MemoriaFeedback.kind(FeedbackKind.nav);
    _finish();
  }

  void _next() {
    MemoriaFeedback.kind(FeedbackKind.nav);
    if (_slide < _totalSlides - 1) {
      _direction = 1;
      setState(() => _slide++);
    } else {
      _finish(widget.isReopened ? null : '');
    }
  }

  void _back() {
    if (_slide > 0) {
      MemoriaFeedback.kind(FeedbackKind.nav);
      _direction = -1;
      setState(() => _slide--);
    }
  }

  void _goToSlide(int index) {
    if (index == _slide) return;
    MemoriaFeedback.kind(FeedbackKind.nav);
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
    final OnboardingStyle s = _s;
    final AppStrings str = widget.strings;
    final List<({String title, String desc, String badge1, String badge2})>
    slides = str.onboardingSlides;
    final ({String title, String desc, String badge1, String badge2}) slide =
        slides[_slide];

    return Material(
      color: Colors.transparent,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: MemoriaGeometry.modalScrimBlur,
          sigmaY: MemoriaGeometry.modalScrimBlur,
        ),
        child: ColoredBox(
          color: s.scrim,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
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

  Widget _header(OnboardingStyle s, AppStrings str) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: s.badgeBg,
            borderRadius: BorderRadius.circular(onboardingRadiusMd),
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
              borderRadius: BorderRadius.circular(onboardingRadiusSm),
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
    OnboardingStyle s,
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
    OnboardingStyle s,
    ({String title, String desc, String badge1, String badge2}) slide,
  ) {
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
        borderRadius: BorderRadius.circular(onboardingRadiusLg),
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
                      cleanBadgeText(item.text),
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

  Widget _inspirationBox(OnboardingStyle s, AppStrings str) {
    final List<({String label, String text})> chips = str.onboardingPrompts;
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
        borderRadius: BorderRadius.circular(onboardingRadiusLg),
        border: Border.all(color: s.highlightsBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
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
          // Sabit aspect ratio çipleri 35px hücrelere sıkıştırıp üst üste
          // bindiriyordu; Wrap içerik genişliğine göre akar ve 44dp korunur.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (int i = 0; i < chips.length; i++)
                InspirationChip(
                  key: Key('onboarding_chip_${chips[i].label}'),
                  chip: chips[i],
                  icon: chipIcons[i % chipIcons.length],
                  s: s,
                  onTap: () {
                    MemoriaFeedback.kind(FeedbackKind.nav);
                    _finish(chips[i].text);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _footer(OnboardingStyle s, AppStrings str) {
    return Container(
      padding: const EdgeInsets.only(top: 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: s.divider)),
      ),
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
                        borderRadius: BorderRadius.circular(onboardingRadiusMd),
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
                    borderRadius: BorderRadius.circular(onboardingRadiusMd),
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

  Widget _hero(OnboardingStyle s, int index) {
    switch (index) {
      case 0:
        return StackedNotesHero(s: s, str: widget.strings);
      case 1:
        return SwipeStageHero(s: s, str: widget.strings);
      case 2:
        return SearchDiceHero(s: s, str: widget.strings);
      default:
        return MemoryCardHero(s: s, str: widget.strings);
    }
  }
}
