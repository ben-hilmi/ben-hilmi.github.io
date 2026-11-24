import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/entry_accents.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/navigation_symbols.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/i18n/timeline_strings.dart';
import '../../core/utils/date_labels.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';
import 'deck_widgets.dart';
import '../../data/models/journal_entry.dart';
import '../../domain/services/swipe_nudge.dart';
import 'day_entry_menu.dart';
import 'journal_photo.dart';
import '../../core/utils/presentation_preferences.dart';
import 'storage_error_notice.dart';
import 'swipe_nudge_overlay.dart';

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
  ///
  /// Paletin tek doğruluk kaynağı [EntryAccent]; bu statik harita yalnızca
  /// mevcut çağıranlar için korunur ve oradan türetilir.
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
    Widget entryAt(int index) => _EntryTile(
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
        blurRadius: focused ? 14 : 9,
        offset: Offset(0, focused ? 4 : 3),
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
          // Ayrı katman olarak çizilir; kartın uniform çerçevesi ve gölgesi
          // değişmez, açık temalarda v120 görünümü korunur.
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
                child: _HeaderNavigation(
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
                  child: _HeaderDate(
                    date: date,
                    tokens: tokens,
                    language: language,
                    isFocused: isFocused,
                  ),
                ),
                Expanded(
                  // Vite `.swipe-guide-hide-content > .entries-container`.
                  // Alt padding, Flutter tarafındaki composer üst boşluğuyla
                  // çift boşluk oluşturmamak için 4px tutulur.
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
                            ? _EmptyPrompt(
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

/// Vite `.no-swipe` üst navigasyon overlay'i: kartın üstünde 5px,
/// yatayda 16px içeride. Tarih başlığıyla arasında sabit bir aralık vardır.
class _HeaderNavigation extends StatelessWidget {
  const _HeaderNavigation({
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
            _HeaderButton(
              key: isFocused ? const Key('deck_settings') : null,
              icon: NavigationSymbols.settings,
              tokens: tokens,
              label: strings.settings,
              onPressed: isFocused ? onSettings : null,
            ),
            _HeaderButton(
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
            _HeaderButton(
              key: isFocused ? const Key('deck_search') : null,
              icon: NavigationSymbols.search,
              tokens: tokens,
              label: strings.searchTitle,
              onPressed: isFocused ? onSearch : null,
            ),
            _HeaderButton(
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

/// Günün tarihi ve haftanın günü.
class _HeaderDate extends StatelessWidget {
  const _HeaderDate({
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
class _EmptyPrompt extends StatelessWidget {
  const _EmptyPrompt({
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
                        child: Icon(
                          Icons.edit_outlined,
                          color: tokens.id == 'blossom'
                              ? tokens.navigationIcon
                              : tokens.highlight.withValues(alpha: .70),
                          size: 21,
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

/// Üst gezinme düğmesi: hafif fiziksel basış ve tek dokunsal tepki.
///
/// `Listener` yalnızca görsel basış durumunu yönetir; kartın kontrol
/// görünürlüğünü izleyen üst `Listener` aynı dokunmayı almaya devam eder.
class _HeaderButton extends StatefulWidget {
  const _HeaderButton({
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
  State<_HeaderButton> createState() => _HeaderButtonState();
}

class _HeaderButtonState extends State<_HeaderButton> {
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

class _EntryTile extends StatefulWidget {
  const _EntryTile({
    required this.entry,
    required this.tokens,
    required this.isFocused,
    this.isHighlighted = false,
    this.showRail = false,
    required this.onDelete,
    required this.onEditEntry,
    required this.onColorChanged,
    required this.onCopyEntry,
    required this.strings,
    this.onControlPointerDown,
    this.controlsVisible,
  });

  final JournalEntry entry;
  final PointerDownEventListener? onControlPointerDown;
  final ValueListenable<bool>? controlsVisible;
  final ThemeTokens tokens;
  final bool isFocused;
  final bool isHighlighted;
  final bool showRail;
  final void Function(JournalEntry entry)? onDelete;
  final void Function(JournalEntry entry)? onEditEntry;
  final void Function(JournalEntry entry, String? color)? onColorChanged;
  final void Function(JournalEntry entry)? onCopyEntry;
  final AppStrings strings;

  @override
  State<_EntryTile> createState() => _EntryTileState();
}

class _EntryTileState extends State<_EntryTile> {
  final GlobalKey _menuButtonKey = GlobalKey();

  JournalEntry get _entry => widget.entry;
  ThemeTokens get _tokens => widget.tokens;

  /// Vite `DayEntryList` options butonu: yalnızca odaklı kartta görünür.
  void _openMenu() {
    final BuildContext? buttonContext = _menuButtonKey.currentContext;
    if (buttonContext == null) return;
    final RenderBox box = buttonContext.findRenderObject()! as RenderBox;
    final Offset global = box.localToGlobal(Offset.zero);
    final Rect rect = global & box.size;
    showDayEntryMenu(
      context: buttonContext,
      tokens: _tokens,
      strings: widget.strings,
      entry: _entry,
      buttonRect: rect,
      onColorSelected: (String? color) =>
          widget.onColorChanged?.call(_entry, color),
      onEdit: () => widget.onEditEntry?.call(_entry),
      onCopy: () => widget.onCopyEntry?.call(_entry),
      onDelete: () => widget.onDelete?.call(_entry),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
    valueListenable: PresentationPreferences.noteAppearance,
    builder: (BuildContext context, String mode, Widget? child) =>
        _buildEntry(context, mode == 'plain'),
  );

  Widget _buildEntry(BuildContext context, bool plain) {
    final ThemeTokens tokens = _tokens;
    final JournalEntry entry = _entry;
    final Color? tint = DayCard.entryBackground(entry.color, tokens);
    final Color accent = EntryAccent.of(entry.color)?.rail ?? tokens.highlight;
    final bool hasSideBySide = entry.image != null && entry.text.isNotEmpty;

    // Vite `.day-card-entry.memory-highlight`: accentSoft zemin + 4px ring.
    final Widget tile = AnimatedContainer(
      key: widget.isHighlighted ? const Key('memory_highlighted_entry') : null,
      duration: motionDuration(context, MemoriaGeometry.memoryReveal),
      curve: motionCurve(context, smoothOutCurve),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      decoration: BoxDecoration(
        color: widget.isHighlighted
            ? tokens.accentSoft
            : plain
            ? Colors.transparent
            : tint ?? tokens.noteBackground,
        borderRadius: BorderRadius.circular(plain ? 0 : 18),
        border: Border.all(
          color: plain
              ? Colors.transparent
              : widget.isHighlighted
              ? tokens.highlight.withValues(alpha: 0.85)
              : entry.color != null
              ? accent.withValues(alpha: 0.35)
              : tokens.entryBorder,
          width: widget.isHighlighted ? 1.2 : 1,
        ),
        boxShadow: widget.isHighlighted
            ? <BoxShadow>[
                BoxShadow(
                  color: tokens.highlight.withValues(alpha: 0.22),
                  blurRadius: 14,
                  spreadRadius: 4,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Stack(
        children: <Widget>[
          ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: widget.isFocused
                  ? MemoriaGeometry.minimumTouchTarget
                  : 0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Vite `day-entry-header`: saat + ruh hali + (odaklıysa) menü.
                Row(
                  children: <Widget>[
                    Text(
                      entry.time,
                      style: TextStyle(
                        color: tokens.entryTime,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                    if (entry.mood != null) ...<Widget>[
                      const SizedBox(width: 8),
                      Text(entry.mood!, style: const TextStyle(fontSize: 12.5)),
                    ],
                    const Spacer(),
                  ],
                ),
                const SizedBox(height: 6),
                if (hasSideBySide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _EntryImage(
                        data: entry.image!,
                        tokens: tokens,
                        sideBySide: true,
                        onTap: () => showImageLightbox(context, entry.image!),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: _body(tokens, entry.text)),
                    ],
                  )
                else ...<Widget>[
                  if (entry.image != null) ...<Widget>[
                    _EntryImage(
                      data: entry.image!,
                      tokens: tokens,
                      sideBySide: false,
                      onTap: () => showImageLightbox(context, entry.image!),
                    ),
                    if (entry.text.isNotEmpty) const SizedBox(height: 8),
                  ],
                  if (entry.text.isNotEmpty)
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        end: widget.isFocused && entry.image == null ? 30 : 0,
                      ),
                      child: _body(tokens, entry.text),
                    ),
                ],
              ],
            ),
          ),
          if (widget.isFocused)
            PositionedDirectional(
              end: 0,
              top: 0,
              child: DeckControlVisibility(
                visible: widget.controlsVisible,
                child: Semantics(
                  button: true,
                  label: widget.strings.settingsMoreOptions,
                  child: Listener(
                    onPointerDown: widget.onControlPointerDown,
                    child: GestureDetector(
                      key: _menuButtonKey,
                      behavior: HitTestBehavior.opaque,
                      onTap: _openMenu,
                      child: SizedBox(
                        width: MemoriaGeometry.minimumTouchTarget,
                        height: MemoriaGeometry.minimumTouchTarget,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Icon(
                            Icons.more_horiz_rounded,
                            key: const Key('entry-options-btn'),
                            size: 20,
                            color: tokens.id == 'blossom'
                                ? tokens.navigationIcon
                                : tokens.extras.iconStroke,
                          ),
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
    if (!plain) return tile;
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        if (widget.showRail)
          Positioned.fill(
            bottom: -14,
            child: IgnorePointer(
              child: CustomPaint(
                painter: _NoteRail(tokens.highlight.withValues(alpha: .32)),
              ),
            ),
          ),
        tile,
        Positioned(
          left: entry.color == null ? 0 : -1,
          top: 28,
          child: IgnorePointer(
            child: Container(
              width: entry.color == null ? 7 : 9,
              height: entry.color == null ? 7 : 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent,
                boxShadow: <BoxShadow>[
                  BoxShadow(color: accent.withValues(alpha: .5), blurRadius: 8),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _body(ThemeTokens tokens, String text) {
    return Listener(
      onPointerDown: (event) {
        if (event.kind == PointerDeviceKind.mouse) {
          widget.onControlPointerDown?.call(event);
        }
      },
      child: SelectableText(
        text,
        style: TextStyle(
          color: tokens.entryText,
          fontSize: 15,
          height: 1.6,
          fontWeight: (tokens.id == 'dim' || tokens.id == 'midnight')
              ? FontWeight.w400
              : FontWeight.w500,
          letterSpacing: -0.12,
        ),
      ),
    );
  }
}

/// Vite `DayEntryList` görseli: data URL çözülür, bozuk veri sessizce
/// yer tutucuya düşer (şifreli yedekten gelen eski kayıtlar dahil).
class _EntryImage extends StatelessWidget {
  const _EntryImage({
    required this.data,
    required this.tokens,
    required this.onTap,
    this.sideBySide = false,
  });

  final String data;
  final ThemeTokens tokens;
  final VoidCallback onTap;
  final bool sideBySide;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(sideBySide ? 12 : 14);
    Widget placeholder() => Container(
      height: 72,
      alignment: Alignment.center,
      color: tokens.entryBg,
      child: Icon(
        Icons.broken_image_outlined,
        size: 20,
        color: tokens.secondaryText,
      ),
    );

    final Widget image = JournalPhoto(
      data: data,
      width: double.infinity,
      height: sideBySide ? double.infinity : null,
      thumbnailWidth: sideBySide ? 256 : 768,
      placeholder: (_) => placeholder(),
    );

    return GestureDetector(
      onTap: onTap,
      child: Container(
        key: const Key('entry_image'),
        width: sideBySide ? 80 : double.infinity,
        constraints: BoxConstraints(
          maxHeight: 200,
          minWidth: sideBySide ? 68 : 0,
        ),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: tokens.entryBorder),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: tokens.cardElevation(false).withValues(alpha: 0.55),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: sideBySide ? AspectRatio(aspectRatio: 1, child: image) : image,
      ),
    );
  }
}

class _NoteRail extends CustomPainter {
  _NoteRail(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (double y = 24; y < size.height; y += 6) {
      canvas.drawLine(
        Offset(3, y),
        Offset(3, (y + 3).clamp(0, size.height).toDouble()),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NoteRail oldDelegate) =>
      oldDelegate.color != color;
}

// Ray gölgesi artık doğrudan tema cardShadow token'ından geliyor.
