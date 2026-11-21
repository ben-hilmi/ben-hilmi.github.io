part of '../onboarding_graphics.dart';

/// Vite `createOnboardingSlides.jsx` slayt 2 — 3B kaydırma sahnesi.
class SwipeStageHero extends StatelessWidget {
  const SwipeStageHero({super.key, required this.s, required this.str});

  final OnboardingStyle s;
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
        borderRadius: BorderRadius.circular(onboardingRadiusSm),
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
        borderRadius: BorderRadius.circular(onboardingRadiusMd),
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
        borderRadius: BorderRadius.circular(onboardingRadiusMd),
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
class SearchDiceHero extends StatelessWidget {
  const SearchDiceHero({super.key, required this.s, required this.str});

  final OnboardingStyle s;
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
        borderRadius: BorderRadius.circular(onboardingRadiusSm),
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
        borderRadius: BorderRadius.circular(onboardingRadiusSm),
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
              borderRadius: BorderRadius.circular(onboardingRadiusXs),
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
        borderRadius: BorderRadius.circular(onboardingRadiusLg),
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
