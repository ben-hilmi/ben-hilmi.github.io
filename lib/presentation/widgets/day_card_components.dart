import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/timeline_strings.dart';
import '../../core/utils/date_labels.dart';
import 'feather_icon.dart';

/// Günün tarihi ve haftanın günü.
class HeaderDate extends StatelessWidget {
  const HeaderDate({
    super.key,
    required this.date,
    required this.tokens,
    required this.language,
    required this.isFocused,
  });

  final DateTime date;
  final ThemeTokens tokens;
  final String language;
  final bool isFocused;

  @override
  Widget build(BuildContext context) {
    final String month = DateLabels.monthName(date.month, language);
    final String dayName = TimelineStrings(language).weekday(date);
    final String weekday =
        (language == 'tr' ? dayName.replaceAll('i', 'İ') : dayName)
            .toUpperCase();

    return Semantics(
      header: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '${date.day} $month ${date.year}',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tokens.dateText,
              fontSize: 26,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
              height: 1.25,
            ),
          ),
          const SizedBox(height: MemoriaGeometry.headerGap),
          Text(
            weekday,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isFocused ? tokens.secondaryText : tokens.dayText,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Boş kartta not yazmaya davet eden metin.
class EmptyPrompt extends StatelessWidget {
  const EmptyPrompt({
    super.key,
    required this.tokens,
    required this.text,
    required this.isFocused,
    this.onTap,
    this.onPointerDown,
  });

  final ThemeTokens tokens;
  final String text;
  final bool isFocused;
  final VoidCallback? onTap;
  final PointerDownEventListener? onPointerDown;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        primary: false,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Listener(
          onPointerDown: onPointerDown,
          child: Semantics(
            button: onTap != null,
            child: GestureDetector(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isFocused ? 260 : 240),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (isFocused) ...<Widget>[
                      ExcludeSemantics(
                        child: FeatherIcon(
                          color: tokens.id == 'blossom'
                              ? tokens.navigationIcon ?? tokens.highlight
                              : tokens.highlight.withValues(alpha: .82),
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: tokens.emptyText,
                        fontSize: isFocused ? 17 : 14,
                        fontWeight: isFocused
                            ? FontWeight.w600
                            : FontWeight.w500,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
