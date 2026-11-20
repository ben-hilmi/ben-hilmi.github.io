import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_locale.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/date_labels.dart';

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
    barrierLabel: strings.settings,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 250),
    transitionBuilder: (BuildContext context, Animation<double> animation,
        Animation<double> secondaryAnimation, Widget child) {
      return FadeTransition(opacity: animation, child: child);
    },
    pageBuilder: (BuildContext context, Animation<double> animation,
        Animation<double> secondaryAnimation) {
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
  double _touchStartX = 0;

  _OnboardingStyle get _s => _OnboardingStyle(widget.tokens);

  void _finish([String? promptText]) {
    Navigator.of(context).pop(promptText);
  }

  void _next() {
    if (_slide < _totalSlides - 1) {
      setState(() => _slide++);
    } else {
      _finish(widget.isReopened ? null : '');
    }
  }

  void _back() {
    if (_slide > 0) setState(() => _slide--);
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
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: ColoredBox(
          color: s.scrim,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              // Vite `OnboardingModal.jsx`: kaplama `overflowY: auto` +
              // `alignItems: center`. İçerik kısaysa dikey ortalanır, uzunsa
              // kaydırılır; böylece küçük ekranlarda taşma olmaz.
              final double minH = math.max(0, c.maxHeight - 32);
              return SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minH),
                  child: Center(
                    child: GestureDetector(
                      onHorizontalDragStart: _onTouchStart,
                      onHorizontalDragEnd: _onTouchEnd,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Container(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            _slide == 0 ? 20 : 24,
                            24,
                            _slide == 0 ? 18 : 22,
                          ),
                          decoration: BoxDecoration(
                            color: s.cardBg,
                            borderRadius: BorderRadius.circular(28),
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
                              _hero(s, _slide),
                              const SizedBox(height: 12),
                              _titleBlock(s, slide),
                              const SizedBox(height: 12),
                              if (_slide == _totalSlides - 1)
                                _inspirationBox(s, str)
                              else
                                _highlightsBox(s, slide),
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
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: s.badgeBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text('✨', style: TextStyle(fontSize: 13)),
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
          onPressed: _finish,
          style: TextButton.styleFrom(
            backgroundColor: s.skipBtnBg,
            foregroundColor: s.skipBtnColor,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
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
            fontSize: 21.5,
            fontWeight: FontWeight.w800,
            color: s.titleColor,
            letterSpacing: -0.3,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          slide.desc,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14.5, height: 1.6, color: s.descColor),
        ),
      ],
    );
  }

  Widget _highlightsBox(
    _OnboardingStyle s,
    ({String title, String desc, String badge1, String badge2}) slide,
  ) {
    // Vite `createOnboardingSlides.jsx`: slayt başına vurgu ikonları.
    const List<List<String>> icons = <List<String>>[
      <String>['💼', '📸'],
      <String>['↔️', '↕️'],
      <String>['🔍', '🎲'],
      <String>['🔐', '💾'],
    ];
    final List<String> pair = icons[_slide];
    final List<({String icon, String text})> items =
        <({String icon, String text})>[
      (icon: pair[0], text: slide.badge1),
      (icon: pair[1], text: slide.badge2),
    ];
    final List<({String icon, String text})> shown =
        _slide == 0 ? items.sublist(0, 1) : items;
    return Container(
      padding: EdgeInsets.fromLTRB(
          14, _slide == 0 ? 11 : 15, 14, _slide == 0 ? 11 : 15),
      decoration: BoxDecoration(
        color: s.highlightsBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: s.highlightsBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final ({String icon, String text}) item in shown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 26,
                    child:
                        Text(item.icon, style: const TextStyle(fontSize: 17)),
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: s.highlightsBg,
        borderRadius: BorderRadius.circular(18),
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
              Text(
                '💡 ${str.onboardingInspirationTitle}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: s.badgeColor,
                ),
              ),
              Text(
                '🔒 ${str.onboardingDemoOffline}',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: s.isDark
                      ? const Color(0xFF6EE7B7)
                      : const Color(0xFF059669),
                ),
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
              for (final ({String icon, String label, String text}) chip
                  in chips)
                _InspirationChip(
                  key: Key('onboarding_chip_${chip.label}'),
                  chip: chip,
                  s: s,
                  onTap: () => _finish(chip.text),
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
            children: <Widget>[
              for (int i = 0; i < _totalSlides; i++)
                GestureDetector(
                  onTap: () => setState(() => _slide = i),
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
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
                      backgroundColor: s.backBtnBg,
                      foregroundColor: s.backBtnColor,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: s.backBtnBorder),
                      ),
                    ),
                    child: Text(
                      str.onboardingBack,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w600),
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
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: ThemeAccents.accentAlpha(widget.tokens.id, .35),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TextButton(
                    key: const Key('onboarding_next'),
                    onPressed: _next,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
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
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (_slide < _totalSlides - 1) ...<Widget>[
                          const SizedBox(width: 6),
                          const Icon(Icons.arrow_forward,
                              size: 14, color: Colors.white),
                        ],
                      ],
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
    required this.s,
    required this.onTap,
  });

  final ({String icon, String label, String text}) chip;
  final _OnboardingStyle s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: s.isDark ? const Color(0x14FFFFFF) : const Color(0xF2FFFFFF),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: s.isDark
                  ? const Color(0x29FFFFFF)
                  : ThemeAccents.accentAlpha(s.tokens.id, .25),
            ),
          ),
          child: Row(
            children: <Widget>[
              Text(chip.icon, style: const TextStyle(fontSize: 15)),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  chip.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: s.highlightTextColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vite `demoDate(year, month, day, withYear)` — kısa yerel tarih.
///
/// Tarayıcının `toLocaleDateString(lang, {day, month:'short', year})` çıktısına
/// yakın bir karşılık; dekoratif demo kartlarında kullanılır.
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
  required String icon,
  required String label,
  required Color labelColor,
  required String date,
  required Color dateColor,
}) {
  return Row(
    children: <Widget>[
      Text(icon, style: const TextStyle(fontSize: 12)),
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
    final bool dark = s.isDark;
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
                  radius: 14,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  gradient: dark
                      ? const <Color>[Color(0xF52E1E48), Color(0xF51C122E)]
                      : const <Color>[Color(0xFFF5EFFE), Color(0xFFEAE0FD)],
                  border:
                      dark ? const Color(0x8CA855F7) : const Color(0x66A855F7),
                  shadow: <BoxShadow>[
                    BoxShadow(
                      color: dark
                          ? const Color(0x59000000)
                          : const Color(0x1FA855F7),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  child: _noteRow(
                    icon: '🎓',
                    label: str.onboardingDemoGrad,
                    labelColor: dark ? Colors.white : const Color(0xEB231441),
                    date: _demoDate(str.language, 2024, 5, 1),
                    dateColor: dark
                        ? const Color(0xFFC8AFFF)
                        : const Color(0xFF6D50AD),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(width: double.infinity, child: _mainNote(dark)),
              const SizedBox(height: 8),
              FractionallySizedBox(
                widthFactor: .92,
                child: _noteShell(
                  radius: 14,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  gradient: dark
                      ? const <Color>[Color(0xF5122442), Color(0xF50C162C)]
                      : const <Color>[Color(0xFFF0F7FF), Color(0xFFDBEAFE)],
                  border:
                      dark ? const Color(0x8C3B82F6) : const Color(0x663B82F6),
                  shadow: <BoxShadow>[
                    BoxShadow(
                      color: dark
                          ? const Color(0x59000000)
                          : const Color(0x1F3B82F6),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  child: _noteRow(
                    icon: '🚗',
                    label: str.onboardingDemoCarGoal,
                    labelColor: dark ? Colors.white : const Color(0xEB142346),
                    date: _demoDate(str.language, 2026, 5, 1),
                    dateColor: dark
                        ? const Color(0xFF93C5FD)
                        : const Color(0xFF2563EB),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mainNote(bool dark) {
    return _noteShell(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      gradient: dark
          ? const <Color>[Color(0xFA261C14), Color(0xFA18120E)]
          : const <Color>[Color(0xFFFFFFFF), Color(0xFFFFFDF7)],
      border: dark ? const Color(0xA6F59E0B) : const Color(0x80F59E0B),
      shadow: dark
          ? const <BoxShadow>[
              BoxShadow(
                color: Color(0xA6000000),
                blurRadius: 30,
                offset: Offset(0, 14),
              ),
              BoxShadow(
                color: Color(0x40F59E0B),
                blurRadius: 0,
                spreadRadius: 1,
              ),
            ]
          : const <BoxShadow>[
              BoxShadow(
                color: Color(0x38F59E0B),
                blurRadius: 28,
                offset: Offset(0, 12),
              ),
              BoxShadow(
                color: Color(0x0F000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color:
                      dark ? const Color(0x26F59E0B) : const Color(0x1FF59E0B),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '⏱️ 09:30',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: dark
                        ? const Color(0xD9FCD34D)
                        : const Color(0xFFB45309),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                _demoDate(str.language, 2025, 5, 1),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color:
                      dark ? const Color(0xFFFCD34D) : const Color(0xFFD97706),
                  letterSpacing: .2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              const Text('💼', style: TextStyle(fontSize: 12)),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  str.onboardingDemoJob,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: dark ? Colors.white : const Color(0xF21E143C),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            str.onboardingDemoOffice,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
              color: dark ? const Color(0xB3F0EBFF) : const Color(0xBF503C8C),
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
    final bool dark = s.isDark;
    final Color peekBg =
        dark ? const Color(0x2E3B82F6) : const Color(0x173B82F6);
    final Color peekBorder =
        dark ? const Color(0x6B60A5FA) : const Color(0x473B82F6);
    final Color peekText =
        dark ? const Color(0xFFBFDBFE) : const Color(0xFF2563EB);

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
                    bg: peekBg,
                    border: peekBorder,
                    color: peekText,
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
                      date:
                          _demoDate(str.language, 2025, 4, 30, withYear: false),
                      label: str.onboardingDemoYesterday,
                      bg: peekBg,
                      border: peekBorder,
                      color: peekText,
                    ),
                    const SizedBox(width: 6),
                    _todayCard(dark),
                    const SizedBox(width: 6),
                    _sidePeek(
                      date:
                          _demoDate(str.language, 2025, 5, 2, withYear: false),
                      label: str.onboardingDemoTomorrow,
                      bg: peekBg,
                      border: peekBorder,
                      color: peekText,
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
                    bg: peekBg,
                    border: peekBorder,
                    color: peekText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _arrowPeek({
    required bool up,
    required String text,
    required Color bg,
    required Color border,
    required Color color,
  }) {
    return Container(
      width: 176,
      height: 26,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            up ? '↑' : '↓',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidePeek({
    required String date,
    required String label,
    required Color bg,
    required Color border,
    required Color color,
  }) {
    return Container(
      width: 70,
      height: 54,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            date,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: color.withOpacity(.78),
            ),
          ),
        ],
      ),
    );
  }

  Widget _todayCard(bool dark) {
    return Container(
      width: 132,
      height: 64,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const <Color>[Color(0xFA101C34), Color(0xFA0A1224)]
              : const <Color>[Color(0xFFFFFFFF), Color(0xFFF0F9FF)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: dark ? const Color(0xB338BDF8) : const Color(0x8038BDF8),
          width: 1.5,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: dark ? const Color(0x380EA5E9) : const Color(0x290E7AD1),
            blurRadius: dark ? 20 : 18,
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
              color: dark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${str.today} · 2025',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: dark ? const Color(0xBFFFFFFF) : const Color(0xAD1E143C),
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
    final bool dark = s.isDark;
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
                  _searchBar(dark),
                  const SizedBox(height: 5),
                  _resultCard(dark),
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

  Widget _searchBar(bool dark) {
    final Color cyan = dark ? const Color(0xFF67E8F9) : const Color(0xFF0891B2);
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: dark ? const Color(0xE6081824) : const Color(0xF2FFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: dark ? const Color(0x9906B6D4) : const Color(0x7306B6D4),
          width: 1.5,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: dark ? const Color(0x3306B6D4) : const Color(0x1F06B6D4),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          const Text('🔍', style: TextStyle(fontSize: 12)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              str.onboardingPromptJobLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: cyan,
              ),
            ),
          ),
          Text(
            '|',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: cyan,
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard(bool dark) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const <Color>[Color(0x4006B6D4), Color(0x400EA5E9)]
              : const <Color>[Color(0xF2ECFEFF), Color(0xF2F0F9FF)],
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: dark ? const Color(0x8C06B6D4) : const Color(0x5906B6D4),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: dark ? const Color(0x3306B6D4) : const Color(0x1A06B6D4),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          const Text('💼', style: TextStyle(fontSize: 11)),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              str.onboardingPromptJobLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: dark ? Colors.white : const Color(0xE61E143C),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[Color(0xFF06B6D4), Color(0xFF0EA5E9)],
              ),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '⚡ ${str.onboardingDemoGo}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dice() {
    return Container(
      width: 54,
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFEC4899), Color(0xFFF43F5E)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x66FFFFFF), width: 1.5),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x73F43F5E),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: const Text('🎲', style: TextStyle(fontSize: 28)),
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
    final bool dark = s.isDark;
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
                text: '✨ ${str.onboardingDemoFirst}',
                bg: dark ? const Color(0x40A855F7) : const Color(0x24A855F7),
                border:
                    dark ? const Color(0x80A855F7) : const Color(0x59A855F7),
                color: dark ? const Color(0xFFC8AFFF) : const Color(0xFF9333EA),
              ),
            ),
            Positioned(
              bottom: 2,
              right: 4,
              child: _floatTag(
                text: '🔒 ${str.onboardingDemoOffline}',
                bg: dark ? const Color(0x3810B981) : const Color(0x2410B981),
                border:
                    dark ? const Color(0x7310B981) : const Color(0x4D10B981),
                color: dark ? const Color(0xFF6EE7B7) : const Color(0xFF059669),
              ),
            ),
            Center(
              child: Container(
                width: 178,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? const <Color>[Color(0xF51E1432), Color(0xF5120C20)]
                        : const <Color>[Color(0xFFFFFFFF), Color(0xFFFDF4FF)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: ThemeAccents.accentAlpha(theme, dark ? .60 : .45),
                    width: 1.5,
                  ),
                  boxShadow: dark
                      ? <BoxShadow>[
                          BoxShadow(
                            color: ThemeAccents.accentAlpha(theme, .30),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                          const BoxShadow(
                            color: Color(0x0FFFFFFF),
                            blurRadius: 0,
                            spreadRadius: 1,
                          ),
                        ]
                      : <BoxShadow>[
                          BoxShadow(
                            color: ThemeAccents.accentAlpha(theme, .20),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                          const BoxShadow(
                            color: Color(0x0A000000),
                            blurRadius: 4,
                            offset: Offset(0, 2),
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
                            color: dark
                                ? ThemeAccents.accentColor(theme)
                                : ThemeAccents.accentColor(theme,
                                    role: 'strong'),
                          ),
                        ),
                        const Spacer(),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: <Color>[fill.start, fill.end],
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '✍️ ${str.onboardingDemoFirst}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: fill.color,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        const Text('✨', style: TextStyle(fontSize: 12)),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            str.onboardingDemoQuestion,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color:
                                  dark ? Colors.white : const Color(0xF21E143C),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        const Text('✍️', style: TextStyle(fontSize: 10)),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            str.onboardingDemoHint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w500,
                              color: dark
                                  ? const Color(0xB3F0EBFF)
                                  : const Color(0xBF503C8C),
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
    required Color bg,
    required Color border,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        text,
        style:
            TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

/// Vite `onboardingStyles(theme)`.
class _OnboardingStyle {
  _OnboardingStyle(this.tokens);

  final ThemeTokens tokens;

  bool get isDark => tokens.isDark;
  bool get isMidnight => tokens.id == 'midnight';
  bool get isDim => tokens.id == 'dim';
  bool get isSage => tokens.id == 'sage';
  bool get isGlass => tokens.id == 'glass';

  Color get scrim => isDark ? const Color(0xC705040C) : const Color(0xA6EBEBF5);

  Color get cardBg => isSage
      ? const Color(0xF7142019)
      : isMidnight
          ? const Color(0xF70E0E16)
          : isDim
              ? const Color(0xF71A1430)
              : isGlass
                  ? const Color(0xE6FFFAEE)
                  : const Color(0xFAFFFFFF);

  Color get cardBorder => isSage
      ? ThemeAccents.accentAlpha('sage', .35)
      : isMidnight
          ? ThemeAccents.accentAlpha('midnight', .3)
          : isDim
              ? ThemeAccents.accentAlpha('dim', .35)
              : isGlass
                  ? const Color(0xF2FFFDF6)
                  : const Color(0xD9D2C8F0);

  Color get cardShadow =>
      isDark ? const Color(0xBF000000) : const Color(0x2E6450C8);

  Color get titleColor => isDark ? Colors.white : const Color(0xF2191432);

  Color get descColor =>
      isDark ? const Color(0xE6F0EBFF) : const Color(0xD93C3250);

  Color get highlightTextColor =>
      isDark ? Colors.white : const Color(0xEB191232);

  Color get highlightsBg => isSage
      ? ThemeAccents.accentAlpha('sage', .08)
      : isMidnight
          ? const Color(0x0FFFFFFF)
          : isDim
              ? const Color(0xA62D2350)
              : const Color(0xD9F5F3FF);

  Color get highlightsBorder => ThemeAccents.accentAlpha(tokens.id, .22);

  Color get badgeBg => ThemeAccents.accentAlpha(tokens.id, .12);
  Color get badgeColor => isDark
      ? ThemeAccents.accentColor(tokens.id)
      : ThemeAccents.accentColor(tokens.id, role: 'strong');
  Color get badgeBorder => ThemeAccents.accentAlpha(tokens.id, .35);

  Color get skipBtnBg =>
      isDark ? const Color(0x14FFFFFF) : const Color(0x0D000000);
  Color get skipBtnBorder =>
      isDark ? const Color(0x26FFFFFF) : const Color(0x14000000);
  Color get skipBtnColor =>
      isDark ? const Color(0xD9FFFFFF) : const Color(0xD93C2D64);

  Color get backBtnBg =>
      isDark ? const Color(0x1FFFFFFF) : const Color(0x0F000000);
  Color get backBtnBorder =>
      isDark ? const Color(0x33FFFFFF) : const Color(0x14000000);
  Color get backBtnColor => isDark ? Colors.white : const Color(0xE61E143C);

  Color get divider =>
      isDark ? const Color(0x1FFFFFFF) : const Color(0x14000000);
  Color get dotInactive =>
      isDark ? const Color(0x47FFFFFF) : const Color(0x33000000);

  Color get ctaStart => mixColors(
      ThemeAccents.accentColor(tokens.id, role: 'strong'),
      const Color(0xFF000000),
      .82);
  Color get ctaEnd => mixColors(
      ThemeAccents.accentColor(tokens.id, role: 'strong'),
      const Color(0xFF000000),
      .70);
}
