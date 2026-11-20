import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/constants/entry_accents.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/timeline_strings.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';
import '../../data/models/journal_entry.dart';

enum _TimelineRowType { header, entry, ad, empty }

/// `ListView.builder` için hafif satır tanımı: girildiğinde karşılık gelen
/// widget üretilir; tüm ay upfront materialize edilmez.
class _TimelineRow {
  const _TimelineRow._({
    required this.type,
    this.dateKey,
    this.entries,
    this.entry,
    this.isLastInGroup,
    this.adWidget,
  });

  factory _TimelineRow.header(String dateKey, List<JournalEntry> entries) =>
      _TimelineRow._(
        type: _TimelineRowType.header,
        dateKey: dateKey,
        entries: entries,
      );

  factory _TimelineRow.entry(
    String dateKey,
    JournalEntry entry,
    bool isLastInGroup,
  ) =>
      _TimelineRow._(
        type: _TimelineRowType.entry,
        dateKey: dateKey,
        entry: entry,
        isLastInGroup: isLastInGroup,
      );

  factory _TimelineRow.ad(Widget? widget) =>
      _TimelineRow._(type: _TimelineRowType.ad, adWidget: widget);

  static const _TimelineRow empty = _TimelineRow._(
    type: _TimelineRowType.empty,
  );

  final _TimelineRowType type;
  final String? dateKey;
  final List<JournalEntry>? entries;
  final JournalEntry? entry;
  final bool? isLastInGroup;
  final Widget? adWidget;
}

/// Vite `TimelineModal.jsx` karşılığı — yalnızca modal İÇERİĞİ.
///
/// Kabuk (`showMemoriaDialog`) çağıran tarafça sağlanır; bu widget
/// `CalendarModal` gibi doğrudan `builder:` içinde kullanılır.
/// - `selectedDateKey` yıl-ayına göre filtreler, günleri azalan sıralar
/// - gün/entry dokunuşu `onDateSelected(key)` sonra varsayılan `Navigator.pop`
/// - 4'ten az gün grubunda son grubun, aksi halde her 4. grubun ardından
///   `adBuilder(groupIndex)` çağrılır
class TimelineModal extends StatelessWidget {
  const TimelineModal({
    super.key,
    required this.entries,
    required this.tokens,
    required this.language,
    required this.selectedDateKey,
    required this.onDateSelected,
    this.onClose,
    this.adBuilder,
  });

  final JournalEntries entries;
  final ThemeTokens tokens;
  final String language;
  final String selectedDateKey;
  final ValueChanged<String> onDateSelected;
  final VoidCallback? onClose;
  final Widget? Function(int groupIndex)? adBuilder;

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = tokens;
    final TimelineStrings s = TimelineStrings(language);
    final DateTime selected = JournalDateUtils.parse(selectedDateKey);
    final String prefix = '${selected.year}-'
        '${selected.month.toString().padLeft(2, '0')}-';
    final List<MapEntry<String, List<JournalEntry>>> groups = entries.entries
        .where((MapEntry<String, List<JournalEntry>> day) =>
            day.key.startsWith(prefix))
        .toList()
      ..sort((MapEntry<String, List<JournalEntry>> a,
              MapEntry<String, List<JournalEntry>> b) =>
          b.key.compareTo(a.key));
    final int total = groups.fold<int>(
      0,
      (int sum, MapEntry<String, List<JournalEntry>> day) =>
          sum + day.value.length,
    );

    final double sideImageWidth =
        (MediaQuery.sizeOf(context).width * 0.22).clamp(72.0, 92.0).toDouble();
    final List<_TimelineRow> rows = _rows(groups);

    return Column(
      key: const Key('timeline_modal'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _header(context, t, s, selected, total),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: motionDuration(context, MemoriaGeometry.modalIn),
          switchInCurve: motionCurve(context, smoothOutCurve),
          switchOutCurve: motionCurve(context, Curves.easeIn),
          child: KeyedSubtree(
            key: ValueKey<String>('timeline_month_$prefix'),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.6,
              ),
              child: ListView.builder(
                key: const Key('timeline_modal_list'),
                // Kısa listeler modalı içeriğe göre sarar; uzun listelerde
                // shrinkWrap tüm satırları ölçmek zorunda olduğu için tembellik
                // kaybolur. Bu eşik yalnızca layout modunu seçer, içerik/sıra aynıdır.
                shrinkWrap: rows.length <= 24,
                padding: const EdgeInsets.fromLTRB(2, 2, 2, 4),
                itemCount: rows.length,
                itemBuilder: (BuildContext context, int index) => _buildRow(
                  context,
                  t,
                  s,
                  rows[index],
                  sideImageWidth,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _close(BuildContext context) {
    MemoriaFeedback.selection();
    if (onClose != null) {
      onClose!();
    } else {
      Navigator.of(context).pop();
    }
  }

  void _goToDay(BuildContext context, String key) {
    MemoriaFeedback.light();
    onDateSelected(key);
    _close(context);
  }

  Widget _header(
    BuildContext context,
    ThemeTokens t,
    TimelineStrings s,
    DateTime selected,
    int total,
  ) {
    final String subtitle =
        '${s.monthYearLabel(selected.year, selected.month)} · '
        '${s.subtitle(total)}';
    return Container(
      key: const Key('timeline_modal_header'),
      padding: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.extras.cardHeaderBorder)),
      ),
      child: Row(
        children: <Widget>[
          Semantics(
            excludeSemantics: true,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: t.accentSoft,
                borderRadius: BorderRadius.circular(
                  MemoriaGeometry.modalRadiusCompact * .5,
                ),
                border: Border.all(color: t.highlight.withOpacity(0.22)),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: t.cardShadow.withOpacity(.35),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                Icons.calendar_month_outlined,
                size: 17,
                color: t.foreground,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  s.title,
                  key: const Key('timeline_modal_title'),
                  style: TextStyle(
                    color: t.entryText,
                    fontFamily: 'Outfit',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Semantics(
                  liveRegion: true,
                  container: true,
                  child: Text(
                    subtitle,
                    key: const Key('timeline_modal_subtitle'),
                    style: TextStyle(
                      color: t.entryTime,
                      fontFamily: 'Outfit',
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: MemoriaGeometry.modalCloseHit,
            height: MemoriaGeometry.modalCloseHit,
            child: Semantics(
              button: true,
              label: MaterialLocalizations.of(context).closeButtonTooltip,
              child: Material(
                color: t.highlight.withOpacity(0.12),
                borderRadius: BorderRadius.circular(
                  MemoriaGeometry.modalRadiusCompact * .6,
                ),
                child: InkWell(
                  key: const Key('timeline_modal_close'),
                  borderRadius: BorderRadius.circular(
                    MemoriaGeometry.modalRadiusCompact * .6,
                  ),
                  onTap: () => _close(context),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        MemoriaGeometry.modalRadiusCompact * .6,
                      ),
                      border: Border.all(
                        color: t.highlight.withOpacity(0.30),
                      ),
                    ),
                    child: ExcludeSemantics(
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: t.foreground,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(ThemeTokens t, TimelineStrings s) {
    return Padding(
      key: const Key('timeline_modal_empty'),
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 8),
      child: SizedBox(
        height: 220,
        child: Center(
          child: Semantics(
            liveRegion: true,
            container: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const ExcludeSemantics(
                  child: Text(
                    '🕰️',
                    style: TextStyle(fontSize: 36, height: 1),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  s.emptyText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: t.entryTime,
                    fontFamily: 'Outfit',
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<_TimelineRow> _rows(
    List<MapEntry<String, List<JournalEntry>>> groups,
  ) {
    if (groups.isEmpty) return const <_TimelineRow>[_TimelineRow.empty];
    final List<_TimelineRow> rows = <_TimelineRow>[];
    for (int index = 0; index < groups.length; index++) {
      final MapEntry<String, List<JournalEntry>> day = groups[index];
      rows.add(_TimelineRow.header(day.key, day.value));
      for (int i = 0; i < day.value.length; i++) {
        rows.add(_TimelineRow.entry(
          day.key,
          day.value[i],
          i == day.value.length - 1,
        ));
      }
      final bool showAdAfterGroup =
          groups.length < 4 ? index == groups.length - 1 : (index + 1) % 4 == 0;
      if (showAdAfterGroup) {
        final Widget? ad = adBuilder?.call(index);
        if (ad != null) {
          rows.add(_TimelineRow.ad(KeyedSubtree(
            key: Key('timeline_modal_ad_$index'),
            child: ad,
          )));
        }
      }
    }
    return rows;
  }

  Widget _buildRow(
    BuildContext context,
    ThemeTokens t,
    TimelineStrings s,
    _TimelineRow row,
    double sideImageWidth,
  ) {
    switch (row.type) {
      case _TimelineRowType.empty:
        return _emptyState(t, s);
      case _TimelineRowType.header:
        // Eski grup: Padding(bottom:16, Column[header, SizedBox(8), cards...]).
        // Boş grupta 8 + 16 = 24px boşluk kalırdı.
        final double gap = (row.entries?.isEmpty ?? true) ? 24 : 8;
        return Padding(
          padding: EdgeInsets.only(bottom: gap),
          child: _groupHeader(context, t, s, row.dateKey!, row.entries!),
        );
      case _TimelineRowType.entry:
        return Padding(
          padding: EdgeInsets.only(bottom: row.isLastInGroup! ? 16 : 8),
          child: _entryCard(
            context,
            t,
            row.dateKey!,
            row.entry!,
            sideImageWidth,
          ),
        );
      case _TimelineRowType.ad:
        return row.adWidget ?? const SizedBox.shrink();
    }
  }

  Widget _groupHeader(
    BuildContext context,
    ThemeTokens t,
    TimelineStrings s,
    String key,
    List<JournalEntry> list,
  ) {
    final DateTime date = JournalDateUtils.parse(key);
    final String label =
        '${date.day} ${s.shortMonth(date.month)} ${date.year}, ${s.weekday(date)}, ${s.totalMemories(list.length)}';
    return Semantics(
      button: true,
      label: label,
      container: true,
      child: ExcludeSemantics(
        child: InkWell(
          key: Key('timeline_modal_day_$key'),
          onTap: () => _goToDay(context, key),
          borderRadius: BorderRadius.circular(
            MemoriaGeometry.modalRadiusCompact * .6,
          ),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: MemoriaGeometry.minimumTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Row(
              children: <Widget>[
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: t.extras.timelineDateBg,
                    borderRadius: BorderRadius.circular(
                      MemoriaGeometry.modalRadiusCompact * .6,
                    ),
                    border: Border.all(color: t.extras.cardHeaderBorder),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: t.cardShadow.withOpacity(.35),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        '${date.day}',
                        style: TextStyle(
                          color: t.foreground,
                          fontFamily: 'Outfit',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          height: 1,
                        ),
                      ),
                      Text(
                        s.shortMonth(date.month),
                        style: TextStyle(
                          color: t.entryTime,
                          fontFamily: 'Outfit',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${s.weekday(date)} · ${date.year}',
                        style: TextStyle(
                          color: t.entryText,
                          fontFamily: 'Outfit',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        s.totalMemories(list.length),
                        style: TextStyle(
                          color: t.entryTime,
                          fontFamily: 'Outfit',
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _entryCard(
    BuildContext context,
    ThemeTokens t,
    String dateKey,
    JournalEntry entry,
    double sideImageWidth,
  ) {
    final bool hasImage = entry.image != null && entry.image!.isNotEmpty;
    final bool sideBySide = hasImage && entry.text.isNotEmpty;
    final Color background = EntryAccent.background(entry.color, t);
    final double weight = (t.id == 'dim' || t.id == 'midnight') ? 450 : 480;
    final TextStyle textStyle = TextStyle(
      color: t.entryText,
      fontFamily: 'Outfit',
      fontSize: 14.5,
      fontWeight: FontWeight.w500,
      fontVariations: <FontVariation>[FontVariation.weight(weight)],
      letterSpacing: -0.12,
      height: 1.55,
    );
    final String semanticLabel = <String>[
      entry.time,
      if (entry.mood != null && entry.mood!.isNotEmpty) entry.mood!,
      if (entry.text.isNotEmpty) entry.text,
    ].join(', ');

    return Semantics(
      button: true,
      label: semanticLabel.isEmpty ? entry.time : semanticLabel,
      container: true,
      child: ExcludeSemantics(
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(
            MemoriaGeometry.modalRadiusCompact * .7,
          ),
          elevation: 0,
          child: InkWell(
            key: Key('timeline_modal_entry_${entry.id}'),
            borderRadius: BorderRadius.circular(
              MemoriaGeometry.modalRadiusCompact * .7,
            ),
            onTap: () => _goToDay(context, dateKey),
            child: Container(
              constraints: const BoxConstraints(
                minHeight: MemoriaGeometry.minimumTouchTarget,
              ),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(
                  MemoriaGeometry.modalRadiusCompact * .7,
                ),
                border: Border.all(color: t.extras.cardHeaderBorder),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: t.cardShadow.withOpacity(.28),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        entry.time,
                        style: TextStyle(
                          color: t.entryTime,
                          fontFamily: 'Outfit',
                          fontSize: 12,
                        ),
                      ),
                      if (entry.mood != null &&
                          entry.mood!.isNotEmpty) ...<Widget>[
                        const SizedBox(width: 6),
                        Text(
                          entry.mood!,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 7),
                  if (sideBySide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _entryImage(
                          entry.image!,
                          t,
                          width: sideImageWidth,
                          square: true,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(entry.text, style: textStyle)),
                      ],
                    )
                  else if (hasImage)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 140),
                      child: _entryImage(
                        entry.image!,
                        t,
                        width: double.infinity,
                        square: false,
                      ),
                    )
                  else
                    Text(entry.text, style: textStyle),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _entryImage(
    String data,
    ThemeTokens t, {
    required double width,
    required bool square,
  }) {
    final Uint8List? bytes = _decodeImage(data);
    final double height = square ? width : 120;
    Widget placeholder() => Container(
          width: width,
          height: height,
          color: t.entryBg,
          alignment: Alignment.center,
          child: Icon(
            Icons.broken_image_outlined,
            size: 20,
            color: t.secondaryText,
          ),
        );

    final Widget image = bytes == null
        ? placeholder()
        : Image.memory(
            bytes,
            width: width,
            height: height,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => placeholder(),
          );

    return Semantics(
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          MemoriaGeometry.modalRadiusCompact * .5,
        ),
        child: SizedBox(width: width, height: height, child: image),
      ),
    );
  }

  static Uint8List? _decodeImage(String value) {
    try {
      final int comma = value.indexOf(',');
      final String payload = value.startsWith('data:') && comma >= 0
          ? value.substring(comma + 1)
          : value;
      return base64Decode(payload);
    } catch (_) {
      return null;
    }
  }
}
