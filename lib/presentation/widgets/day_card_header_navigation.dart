import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/navigation_symbols.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';

/// Vite `.no-swipe` üst navigasyon overlay'i: kartın üstünde 5px,
/// yatayda 16px içeride. Tarih başlığıyla arasında sabit bir aralık vardır.
class HeaderNavigation extends StatelessWidget {
  const HeaderNavigation({
    super.key,
    required this.date,
    required this.tokens,
    required this.language,
    required this.isFocused,
    this.onSettings,
    this.onCalendar,
    this.onSearch,
    this.onToggleTimeline,
  });

  final DateTime date;
  final ThemeTokens tokens;
  final String language;
  final bool isFocused;
  final VoidCallback? onSettings;
  final VoidCallback? onCalendar;
  final VoidCallback? onSearch;
  final VoidCallback? onToggleTimeline;

  @override
  Widget build(BuildContext context) {
    final int yearDelta = date.year - DateTime.now().year;
    final AppStrings strings = AppStrings(language);
    final String yearBadge = strings.relativeYear(yearDelta);
    final Color badgeBase = yearDelta < 0 ? tokens.highlight : tokens.dateText;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Row(
          children: <Widget>[
            HeaderButton(
              key: isFocused ? const Key('deck_settings') : null,
              icon: NavigationSymbols.settings,
              tokens: tokens,
              label: strings.settings,
              onPressed: isFocused ? onSettings : null,
            ),
            HeaderButton(
              key: isFocused ? const Key('deck_calendar_button') : null,
              icon: NavigationSymbols.calendar,
              tokens: tokens,
              label: strings.goToDate,
              onPressed: isFocused ? onCalendar : null,
            ),
          ],
        ),
        // Vite `nav-year-slot { flex:1; justify-content:center }`: rozet
        // varsa da yoksa da aynı merkezi slot korunur; butonlar simetrik kalır.
        Expanded(
          child: Center(
            child: yearBadge.isEmpty
                ? null
                : Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBase.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(
                        MemoriaGeometry.navButton / 2,
                      ),
                      border: Border.all(
                        color: badgeBase.withValues(alpha: 0.22),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      yearBadge,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.id == 'midnight'
                            ? tokens.foreground
                            : tokens.dateText,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        height: 1.2,
                      ),
                    ),
                  ),
          ),
        ),
        Row(
          children: <Widget>[
            HeaderButton(
              key: isFocused ? const Key('deck_search') : null,
              icon: NavigationSymbols.search,
              tokens: tokens,
              label: strings.searchTitle,
              onPressed: isFocused ? onSearch : null,
            ),
            HeaderButton(
              key: isFocused ? const Key('deck_timeline_toggle') : null,
              icon: NavigationSymbols.summary,
              tokens: tokens,
              label: strings.timelineTitle,
              onPressed: isFocused ? onToggleTimeline : null,
            ),
          ],
        ),
      ],
    );
  }
}

/// Üst gezinme düğmesi: hafif fiziksel basış ve tek dokunsal tepki.
class HeaderButton extends StatefulWidget {
  const HeaderButton({
    super.key,
    required this.icon,
    required this.tokens,
    required this.label,
    this.onPressed,
  });

  final IconData icon;
  final ThemeTokens tokens;
  final String label;
  final VoidCallback? onPressed;

  @override
  State<HeaderButton> createState() => _HeaderButtonState();
}

class _HeaderButtonState extends State<HeaderButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  void _handlePressed() {
    final VoidCallback? action = widget.onPressed;
    if (action == null) return;
    MemoriaFeedback.selection();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens tokens = widget.tokens;
    final bool compact = MemoriaGeometry.isCompact(MediaQuery.sizeOf(context));
    final double hitSize = Theme.of(context).platform == TargetPlatform.android
        ? 48
        : MemoriaGeometry.minimumTouchTarget;
    final Color iconColor = tokens.navigationIcon ?? tokens.foreground;
    final double frameSize = compact
        ? MemoriaGeometry.navButtonCompact
        : MemoriaGeometry.navButton;
    final double frameRadius = compact
        ? MemoriaGeometry.navRadiusCompact
        : MemoriaGeometry.navRadius;
    return Tooltip(
      message: widget.label,
      excludeFromSemantics: true,
      child: Semantics(
        label: widget.label,
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _setPressed(widget.onPressed != null),
          onPointerUp: (_) => _setPressed(false),
          onPointerCancel: (_) => _setPressed(false),
          child: AnimatedScale(
            scale: _pressed ? .94 : 1,
            duration: motionDuration(
              context,
              const Duration(milliseconds: 110),
            ),
            curve: motionCurve(context, cardSpringCurve),
            child: SizedBox.square(
              dimension: hitSize,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Center(
                    child: SizedBox.square(
                      dimension: frameSize,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(frameRadius),
                          border: Border.all(
                            color: tokens.navButtonBorder.withValues(
                              alpha: .14,
                            ),
                          ),
                          color: Color.lerp(
                            tokens.cardBgFocus,
                            tokens.navButtonBg,
                            .48,
                          ),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: tokens.cardShadow,
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    style: IconButton.styleFrom(
                      foregroundColor: iconColor,
                      overlayColor: tokens.accentSoft,
                    ),
                    iconSize: MemoriaGeometry.navIcon,
                    icon: Icon(widget.icon),
                    onPressed: _handlePressed,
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
