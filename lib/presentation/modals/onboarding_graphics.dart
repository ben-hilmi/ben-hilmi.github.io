import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/semantic_colors.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/i18n/app_locale.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/date_labels.dart';
import 'onboarding_style.dart';

part 'onboarding/onboarding_navigation_graphics.dart';
part 'onboarding/onboarding_story_graphics.dart';

/// Vite `cleanBadgeText` — baştaki emojiyi vurgu metninden temizler.
String cleanBadgeText(String text) {
  final RegExp leading = RegExp(
    '^(?:[\u{1F300}-\u{1FAFF}\u{2190}-\u{21FF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}]+\\s*)+',
    unicode: true,
  );
  return text.replaceFirst(leading, '').trim();
}

class InspirationChip extends StatelessWidget {
  const InspirationChip({
    super.key,
    required this.chip,
    required this.icon,
    required this.s,
    required this.onTap,
  });

  final ({String icon, String label, String text}) chip;
  final IconData icon;
  final OnboardingStyle s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: chip.label,
      child: SizedBox(
        height: MemoriaGeometry.minimumTouchTarget,
        child: Material(
          color: s.isDark
              ? ThemeAccents.accentAlpha(s.tokens.id, .08)
              : s.tokens.cardBg,
          borderRadius: BorderRadius.circular(onboardingRadiusMd),
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(onboardingRadiusMd),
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
class StackedNotesHero extends StatelessWidget {
  const StackedNotesHero({super.key, required this.s, required this.str});

  final OnboardingStyle s;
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
                  radius: onboardingRadiusMd,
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
                  radius: onboardingRadiusMd,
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
      radius: onboardingRadiusLg,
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
                  borderRadius: BorderRadius.circular(onboardingRadiusXs),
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
