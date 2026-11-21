import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/date_labels.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../data/models/journal_entry.dart';

/// v120 `timeline` görünümü: günler özet akışı (native ad Faz 5'te eklenir).
class TimelineView extends StatelessWidget {
  const TimelineView({
    super.key,
    required this.entries,
    required this.tokens,
    required this.language,
    required this.selectedDateKey,
    required this.onDateSelected,
  });

  final JournalEntries entries;
  final ThemeTokens tokens;
  final String language;
  final String selectedDateKey;
  final void Function(String dateKey) onDateSelected;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings(language);
    final List<String> keys = entries.keys.toList()..sort();
    final Iterable<String> descending = keys.reversed;

    if (keys.isEmpty) {
      return Center(
        child: Semantics(
          liveRegion: true,
          child: Text(
            s.noEntries,
            style: TextStyle(
              color: tokens.secondaryText,
              fontFamily: 'Outfit',
              fontSize: 15,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      itemCount: keys.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (BuildContext context, int index) {
        final String key = descending.elementAt(index);
        final List<JournalEntry> list = entries[key] ?? <JournalEntry>[];
        final bool selected = key == selectedDateKey;
        final String label =
            '${DateLabels.format(key, language)}, ${s.notesCount(list.length)}';
        return Semantics(
          button: true,
          selected: selected,
          label: label,
          container: true,
          child: ExcludeSemantics(
            child: InkWell(
              key: Key('timeline_day_$key'),
              borderRadius: BorderRadius.circular(
                MemoriaGeometry.modalRadiusCompact * .9,
              ),
              onTap: () {
                MemoriaFeedback.light();
                onDateSelected(key);
              },
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: MemoriaGeometry.minimumTouchTarget,
                ),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: tokens.cardBg,
                  borderRadius: BorderRadius.circular(
                    MemoriaGeometry.modalRadiusCompact * .9,
                  ),
                  border: Border.all(
                    color: selected ? tokens.highlight : tokens.navBorder,
                    width: selected ? 1.5 : 1,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      // cardShadow zaten tema başına doğru alfa ile tanımlı;
                      // üstüne .35 çarpanı gölgeyi görünmez kılıyordu.
                      color: tokens.cardShadow,
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          DateLabels.format(key, language),
                          style: TextStyle(
                            color: tokens.dateText,
                            fontFamily: 'Outfit',
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          s.notesCount(list.length),
                          style: TextStyle(
                            color: tokens.secondaryText,
                            fontFamily: 'Outfit',
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...list
                        .take(3)
                        .map(
                          (JournalEntry entry) => Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${entry.time}  ${entry.text}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tokens.secondaryText,
                                fontFamily: 'Outfit',
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
