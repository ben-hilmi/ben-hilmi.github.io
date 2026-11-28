part of '../onboarding_graphics.dart';

/// Vite `createOnboardingSlides.jsx` slayt 4 — parlayan hafıza kartı.
class MemoryCardHero extends StatelessWidget {
  const MemoryCardHero({super.key, required this.s, required this.str});

  final OnboardingStyle s;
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
                border: MemoriaSemanticColors.success(theme)
                    .withValues(alpha: .45),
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
                  borderRadius: BorderRadius.circular(onboardingRadiusLg),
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
                              borderRadius: BorderRadius.circular(
                                onboardingRadiusXs,
                              ),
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
                                      fontSize: 11,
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
        borderRadius: BorderRadius.circular(onboardingRadiusMd),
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
