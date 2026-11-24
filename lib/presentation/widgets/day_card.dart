import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/entry_accents.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/motion.dart';
import '../../data/models/journal_entry.dart';
import '../../domain/services/swipe_nudge.dart';
import 'day_card_components.dart';
import 'day_card_header_navigation.dart';
import 'day_entry_tile.dart';
import 'deck_widgets.dart';
import 'swipe_nudge_overlay.dart';

export 'day_card_components.dart';
export 'day_card_header_navigation.dart';
export 'day_entry_tile.dart';

/// Referans tasarıma uygun gün kartı:
/// - Üstte Ayarlar, Takvim, Arama ve Akış kısayolları
/// - Merkezlenmiş "19 Kasım 2026" ve "PERŞEMBE" başlık grubu
/// - Boş durumda altın sarısı "Bugün neyi hatırlamak istersin?" sorusu
/// - Odaklanmamış yan kartlar için hayalet görünüm
class DayCard extends StatelessWidget {
  const DayCard({
    super.key,
    required this.dateKey,
    required this.entries,
    required this.tokens,
    required this.language,
    this.onDelete,
    this.onCompose,
    this.onSettings,
    this.onCalendar,
    this.onSearch,
    this.onToggleTimeline,
    this.onEditEntry,
    this.onColorChanged,
    this.onCopyEntry,
    this.isFocused = false,
    this.animateDeckOpacity = true,
    this.paintShadow = true,
    this.controlsVisible,
    this.entriesController,
    this.onEntriesPointerDown,
    this.onControlPointerDown,
    this.isNudging = false,
    this.nudgeProgress,
    this.highlightedEntryId,
    this.revealEntryId,
  });

  final String dateKey;
  final List<JournalEntry> entries;
  final ThemeTokens tokens;
  final String language;
  final void Function(JournalEntry entry)? onDelete;
  final VoidCallback? onCompose;
  final VoidCallback? onSettings;
  final VoidCallback? onCalendar;
  final VoidCallback? onSearch;
  final VoidCallback? onToggleTimeline;

  /// Vite `onEdit` → composer doldurma.
  final void Function(JournalEntry entry)? onEditEntry;

  /// Vite `onUpdate(id, { color })`: `null` renk varsayılana döner.
  final void Function(JournalEntry entry, String? color)? onColorChanged;

  /// Vite `onCopy`: panoya kopyalama + başarı toast'ı.
  final void Function(JournalEntry entry)? onCopyEntry;
  final bool isFocused;
  final bool animateDeckOpacity;
  final bool paintShadow;
  final ValueListenable<bool>? controlsVisible;
  final ScrollController? entriesController;
  final PointerDownEventListener? onEntriesPointerDown;
  final PointerDownEventListener? onControlPointerDown;

  /// Vite `useSwipeNudge`: yalnızca odaktaki kart kaydırılırken gösterilir.
  final bool isNudging;
  final ValueListenable<double>? nudgeProgress;

  /// Vite `highlightedEntryId`: rastgele anı seçildiğinde 7 sn vurgulanan not.
  final String? highlightedEntryId;
  final String? revealEntryId;

  /// Vite `NOTE_ACCENTS`: nota renk verildiğinde nokta/rail aksanı.
  static final Map<String, Color> noteAccents = <String, Color>{
    for (final EntryAccent accent in EntryAccent.all) accent.id: accent.rail,
  };

  /// Geriye dönük uyumluluk: nokta rengi = `NOTE_ACCENTS`.
  static final Map<String, Color> entryColors = noteAccents;

  /// Vite `getEntryBg` + `getDayEntryBackground`: saydamlık üçte bir azaltılır.
  static Color? entryBackground(String? color, ThemeTokens tokens) {
    if (color == null) return null;
    return EntryAccent.background(color, tokens);
  }

  Widget _buildEntries(AppStrings strings) {
    Widget entryAt(int index) => EntryTile(
      entry: entries[index],
      showRail: index < entries.length - 1,
      tokens: tokens,
      isFocused: isFocused,
      isHighlighted: entries[index].id == highlightedEntryId,
      onDelete: onDelete,
      onEditEntry: onEditEntry,
      onColorChanged: onColorChanged,
      onCopyEntry: onCopyEntry,
      strings: strings,
      onControlPointerDown: onControlPointerDown,
      controlsVisible: controlsVisible,
    );
    final int anchor = revealEntryId == null
        ? -1
        : entries.indexWhere((entry) => entry.id == revealEntryId);
    if (anchor <= 0) {
      return ListView.separated(
        controller: entriesController,
        primary: false,
        padding: EdgeInsets.zero,
        itemCount: entries.length,
        separatorBuilder: (_, _) =>
            const SizedBox(height: MemoriaGeometry.entryGap),
        itemBuilder: (_, index) => entryAt(index),
      );
    }

    const center = Key('revealed_entry_sliver');
    Widget paddedEntry(int index) => Padding(
      padding: EdgeInsets.only(
        bottom: index < entries.length - 1 ? MemoriaGeometry.entryGap : 0,
      ),
      child: entryAt(index),
    );
    return CustomScrollView(
      key: ValueKey(revealEntryId),
      controller: entriesController,
      primary: false,
      center: center,
      anchor: .22,
      slivers: <Widget>[
        SliverList.builder(
          itemCount: anchor,
          itemBuilder: (_, index) => paddedEntry(anchor - 1 - index),
        ),
        SliverList.builder(
          key: center,
          itemCount: entries.length - anchor,
          itemBuilder: (_, index) => paddedEntry(anchor + index),
        ),
      ],
    );
  }

  static List<BoxShadow> shadows(ThemeTokens tokens, {required bool focused}) {
    final Color shade = tokens.id == 'blossom'
        ? const Color(0xFF795462)
        : tokens.cardElevation(focused);
    return <BoxShadow>[
      BoxShadow(
        color: shade.withAlpha(focused ? 0x2B : 0x17),
        blurRadius: focused
            ? MemoriaGeometry.shadowBlurLg
            : MemoriaGeometry.shadowBlurMd,
        offset: Offset(
          0,
          focused
              ? MemoriaGeometry.shadowOffsetLg
              : MemoriaGeometry.shadowOffsetMd,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final DateTime date = JournalDateUtils.parse(dateKey);
    final AppStrings strings = AppStrings(language);
    final BorderRadius radius = BorderRadius.circular(
      MemoriaGeometry.cardRadius,
    );
    Widget card = Container(
      decoration: BoxDecoration(
        color: tokens.cardBackground(isFocused),
        borderRadius: radius,
        border: Border.all(
          color: tokens.cardOutline(isFocused),
          width: MemoriaGeometry.cardBorderWidth,
        ),
        boxShadow: paintShadow ? shadows(tokens, focused: isFocused) : null,
      ),
      // Başlık ve liste boşlukları kartın içinde ayrı düzenlenir.
      child: Stack(
        children: <Widget>[
          // Koyu temalarda üst kenarda ince bir yansıma (specular highlight).
          if (tokens.isDark)
            Positioned(
              top: 0,
              left: MemoriaGeometry.headerHorizontalPadding,
              right: MemoriaGeometry.headerHorizontalPadding,
              child: IgnorePointer(
                child: Container(
                  height: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[
                        Colors.transparent,
                        Color.lerp(
                          tokens.cardOutline(isFocused),
                          tokens.highlight,
                          .22,
                        )!,
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            top: MemoriaGeometry.navTopOffset,
            left: MemoriaGeometry.navInset,
            right: MemoriaGeometry.navInset,
            child: DeckControlVisibility(
              visible: controlsVisible,
              child: Listener(
                onPointerDown: onControlPointerDown,
                child: HeaderNavigation(
                  tokens: tokens,
                  language: language,
                  date: date,
                  isFocused: isFocused,
                  onSettings: onSettings,
                  onCalendar: onCalendar,
                  onSearch: onSearch,
                  onToggleTimeline: onToggleTimeline,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    MemoriaGeometry.headerHorizontalPadding,
                    MemoriaGeometry.headerTopPadding,
                    MemoriaGeometry.headerHorizontalPadding,
                    MemoriaGeometry.headerBottomPadding,
                  ),
                  child: HeaderDate(
                    date: date,
                    tokens: tokens,
                    language: language,
                    isFocused: isFocused,
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      MemoriaGeometry.entryListHorizontalPadding,
                      MemoriaGeometry.entryListTopPadding,
                      MemoriaGeometry.entryListHorizontalPadding,
                      4,
                    ),
                    child: Opacity(
                      opacity: isNudging ? 0 : 1,
                      child: IgnorePointer(
                        ignoring: isNudging,
                        child: entries.isEmpty
                            ? EmptyPrompt(
                                tokens: tokens,
                                text: strings.emptyPrompt,
                                isFocused: isFocused,
                                onTap: onCompose,
                                onPointerDown: onControlPointerDown,
                              )
                            : Listener(
                                onPointerDown: onEntriesPointerDown,
                                child: _buildEntries(strings),
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (tokens.cardBlur > 0) {
      card = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: tokens.cardBlur,
            sigmaY: tokens.cardBlur,
          ),
          child: card,
        ),
      );
    }

    final Widget visibleCard = !animateDeckOpacity
        ? card
        : AnimatedOpacity(
            duration: motionDuration(context, MemoriaGeometry.cardOpacity),
            curve: motionCurve(context, smoothOutCurve),
            opacity: isFocused ? 1.0 : 0.6,
            child: card,
          );
    if (!isNudging || nudgeProgress == null) return visibleCard;
    return ValueListenableBuilder<double>(
      valueListenable: nudgeProgress!,
      builder: (BuildContext context, double progress, Widget? child) =>
          Transform.translate(
            offset: SwipeNudgeVisual.cardOffset(progress),
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                child!,
                SwipeNudgeOverlay(
                  progress: progress,
                  tokens: tokens,
                  language: language,
                ),
              ],
            ),
          ),
      child: visibleCard,
    );
  }
}
