import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/date_labels.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';
import '../../data/models/journal_entry.dart';

/// Takvim PDF butonunun ay farkındalığı için geri çağrı sözleşmesi.
/// Vite `downloadMonthPdf` görüntülenen ayın `YYYY-MM-` önekini geçirir.
typedef CalendarPdfExportCallback = Future<void> Function(String monthPrefix);

/// v120 `CalendarModal.jsx` karşılığı.
///
/// - panel `min(420px, 100%)`, radius 24, `16px` iç boşluk (ortak dialog kabuğu)
/// - ay başlığına dokununca 12 yıllık (4 kolonlu) seçici
/// - dokunma 38 px / fare 40 px yatay, 45 px dikey eşikli kaydırma;
///   kaydırmadan sonra 220 ms boyunca gün dokunuşları bastırılır
/// - hücrelerde seçili gün, bugün, hafta sonu, gelecek, not/fotoğraf durumları
/// - altta "Aylık Akış", isteğe bağlı PDF ve "Bugüne Dön" aksiyonları
class CalendarModal extends StatefulWidget {
  const CalendarModal({
    super.key,
    required this.selectedDateKey,
    required this.tokens,
    required this.language,
    required this.onSelected,
    this.entries = const <String, List<JournalEntry>>{},
    this.onMonthSummary,
    this.onToday,
    this.onExportPdf,
    this.pdfError,
    this.now,
  });

  final String selectedDateKey;
  final ThemeTokens tokens;
  final String language;
  final void Function(String dateKey) onSelected;
  final JournalEntries entries;
  final VoidCallback? onMonthSummary;
  final VoidCallback? onToday;

  /// Yalnızca verildiğinde alt satırda PDF butonu gösterilir.
  /// Hata fırlatırsa modal kendi hata mesajını gösterir; başarıda kapanmaz
  /// (kapatma kararı çağırana aittir).
  final CalendarPdfExportCallback? onExportPdf;

  /// Dışarıdan dayatılan PDF hata mesajı (ör. export servisinin mesajı).
  /// Verilmezse hata, yerelleştirilmiş varsayılan mesajla gösterilir.
  final String? pdfError;

  /// Zaman eşiği testlerinin deterministik olması için enjekte edilebilir saat.
  /// Verilmezse sistem saati kullanılır.
  final DateTime Function()? now;

  @override
  State<CalendarModal> createState() => _CalendarModalState();
}

/// Vite `slideDir`: `next` / `prev` / `fade`.
enum _CalendarSlide { next, prev, fade }

class _PointerStart {
  const _PointerStart(this.pointer, this.position, this.time, this.kind);

  final int pointer;
  final Offset position;
  final DateTime time;
  final PointerDeviceKind kind;
}

class _CalendarModalState extends State<CalendarModal>
    with SingleTickerProviderStateMixin {
  late DateTime _month;
  bool _yearPicker = false;
  late int _decadeStart;

  _CalendarSlide _slideDir = _CalendarSlide.fade;
  late final AnimationController _gridController;

  _PointerStart? _pointerStart;
  DateTime? _lastSwipeAt;

  bool _pdfBusy = false;
  String? _pdfError;

  @override
  void initState() {
    super.initState();
    final DateTime selected = JournalDateUtils.parse(widget.selectedDateKey);
    _month = DateTime(selected.year, selected.month, 1);
    _decadeStart = (selected.year ~/ 12) * 12;
    _gridController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..forward();
  }

  @override
  void dispose() {
    _gridController.dispose();
    super.dispose();
  }

  AppStrings get _s => AppStrings(widget.language);

  /// Enjekte edilebilir saat (deterministik testler için).
  DateTime Function() get now => widget.now ?? DateTime.now;

  bool get _tapSuppressed {
    final DateTime? last = _lastSwipeAt;
    return last != null &&
        now().difference(last) < const Duration(milliseconds: 220);
  }

  void _markSwipe() => _lastSwipeAt = now();

  void _replayGridAnimation() {
    _gridController
      ..reset()
      ..forward();
  }

  void _shiftMonth(int delta) {
    MemoriaFeedback.selection();
    setState(() {
      _month = DateTime(_month.year, _month.month + delta, 1);
      _slideDir = delta > 0 ? _CalendarSlide.next : _CalendarSlide.prev;
      _replayGridAnimation();
    });
  }

  void _shiftYear(int delta) {
    MemoriaFeedback.selection();
    setState(() {
      _month = DateTime(_month.year + delta, _month.month, 1);
      _slideDir = delta > 0 ? _CalendarSlide.next : _CalendarSlide.prev;
      _replayGridAnimation();
    });
  }

  void _openYearPicker() {
    MemoriaFeedback.selection();
    setState(() {
      _decadeStart = (_month.year ~/ 12) * 12;
      _yearPicker = true;
      _slideDir = _CalendarSlide.fade;
      _replayGridAnimation();
    });
  }

  void _closeYearPicker() {
    MemoriaFeedback.selection();
    setState(() {
      _yearPicker = false;
      _slideDir = _CalendarSlide.fade;
      _replayGridAnimation();
    });
  }

  void _selectYear(int year) {
    MemoriaFeedback.selection();
    setState(() {
      _slideDir = year > _month.year
          ? _CalendarSlide.next
          : (year < _month.year ? _CalendarSlide.prev : _CalendarSlide.fade);
      _month = DateTime(year, _month.month, 1);
      _yearPicker = false;
      _replayGridAnimation();
    });
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_yearPicker) return;
    // Yalnızca ilk parmak kaydırmayı yönetir (Vite: touches.length === 1).
    if (_pointerStart != null) return;
    _pointerStart = _PointerStart(
      event.pointer,
      event.position,
      now(),
      event.kind,
    );
  }

  void _handlePointerUp(PointerUpEvent event) {
    final _PointerStart? start = _pointerStart;
    if (start == null || start.pointer != event.pointer) return;
    _pointerStart = null;
    if (_yearPicker) return;

    if (now().difference(start.time) > const Duration(milliseconds: 800)) {
      return;
    }

    final double deltaX = event.position.dx - start.position.dx;
    final double deltaY = event.position.dy - start.position.dy;
    final double absX = deltaX.abs();
    final double absY = deltaY.abs();
    final bool mouse =
        start.kind == PointerDeviceKind.mouse ||
        start.kind == PointerDeviceKind.trackpad;
    final double horizontalThreshold = mouse ? 40 : 38;

    if (absX > horizontalThreshold && absX > absY * 1.2) {
      _markSwipe();
      _shiftMonth(deltaX < 0 ? 1 : -1);
      return;
    }
    if (absY > 45 && absY > absX * 1.2) {
      _markSwipe();
      _shiftYear(deltaY < 0 ? 1 : -1);
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (_pointerStart?.pointer == event.pointer) _pointerStart = null;
  }

  void _selectToday() {
    MemoriaFeedback.selection();
    final DateTime today = now();
    final bool samePage =
        !_yearPicker &&
        _month.year == today.year &&
        _month.month == today.month;
    final bool isPast =
        _month.year < today.year ||
        (_month.year == today.year && _month.month < today.month);
    setState(() {
      _slideDir = samePage
          ? _CalendarSlide.fade
          : (isPast ? _CalendarSlide.next : _CalendarSlide.prev);
      _month = DateTime(today.year, today.month, 1);
      _yearPicker = false;
      _replayGridAnimation();
    });
    widget.onToday?.call();
  }

  String? get _pdfStatus {
    if (_pdfBusy) return _s.pdfPreparing;
    return widget.pdfError ?? _pdfError;
  }

  Future<void> _handleExportPdf() async {
    final CalendarPdfExportCallback? export = widget.onExportPdf;
    if (export == null || _pdfBusy) return;
    MemoriaFeedback.selection();
    setState(() {
      _pdfBusy = true;
      _pdfError = null;
    });
    try {
      await export(_monthKeyPrefix);
    } catch (_) {
      if (!mounted) return;
      setState(() => _pdfError = widget.pdfError ?? _s.pdfError);
    } finally {
      if (mounted) setState(() => _pdfBusy = false);
    }
  }

  String get _shortMonthName {
    final String name = DateLabels.monthName(_month.month, widget.language);
    return name.substring(0, name.length < 3 ? name.length : 3);
  }

  String get _monthKeyPrefix =>
      '${_month.year}-${_month.month.toString().padLeft(2, '0')}-';

  int get _monthNotes {
    int total = 0;
    for (final MapEntry<String, List<JournalEntry>> day
        in widget.entries.entries) {
      if (day.key.startsWith(_monthKeyPrefix)) total += day.value.length;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = widget.tokens;
    final String? status = _pdfStatus;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _yearPicker ? null : _handlePointerDown,
      onPointerUp: _yearPicker ? null : _handlePointerUp,
      onPointerCancel: _yearPicker ? null : _handlePointerCancel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _header(context, t),
          if (status != null) ...<Widget>[
            const SizedBox(height: 10),
            _pdfStatusBanner(t, status),
          ],
          const SizedBox(height: 12),
          if (_yearPicker)
            _yearGrid(context, t)
          else
            ..._calendarBody(context, t),
        ],
      ),
    );
  }

  Widget _animatedGrid(BuildContext context, Widget child) {
    final bool reduced = reduceMotion(context);
    final Curve curve = motionCurve(context, smoothOutCurve);
    // Yatay kayma mesafesi takvim hücresi token'ından türetilir (eski 14 px).
    const double slideDistance = MemoriaGeometry.calendarCell / 3;
    return AnimatedBuilder(
      animation: _gridController,
      child: child,
      builder: (BuildContext context, Widget? grid) {
        final double progress = reduced ? 1 : _gridController.value;
        final double eased = curve.transform(progress);
        Offset offset = Offset.zero;
        double scale = 1;
        if (!reduced) {
          switch (_slideDir) {
            case _CalendarSlide.next:
              offset = Offset(slideDistance * (1 - eased), 0);
              break;
            case _CalendarSlide.prev:
              offset = Offset(-slideDistance * (1 - eased), 0);
              break;
            case _CalendarSlide.fade:
              scale = 0.985 + 0.015 * eased;
              break;
          }
        }
        return Opacity(
          opacity: reduced ? 1 : 0.4 + 0.6 * eased,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.translationValues(offset.dx, offset.dy, 0)
              ..scaleByDouble(scale, scale, 1.0, 1.0),
            child: grid ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }

  /// Kart yüzeylerinde kullanılan yumuşak, temadan gelen gölge.
  BoxShadow _softShadow(ThemeTokens t) => BoxShadow(
    color: t.cardShadowFocus.withValues(alpha: .45),
    blurRadius: MemoriaGeometry.modalPadding * .5,
    offset: const Offset(0, 2),
  );

  Widget _pdfStatusBanner(ThemeTokens t, String message) {
    final bool error = _pdfBusy
        ? false
        : (widget.pdfError ?? _pdfError) != null;
    return Semantics(
      container: true,
      liveRegion: true,
      label: message,
      child: ExcludeSemantics(
        child: Container(
          key: const Key('calendar_pdf_status'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: error ? t.highlight.withValues(alpha: .12) : t.entryBg,
            borderRadius: BorderRadius.circular(
              MemoriaGeometry.modalRadiusCompact * .5,
            ),
            border: Border.all(
              color: error
                  ? t.highlight.withValues(alpha: .35)
                  : t.extras.modalInputBorder,
            ),
            boxShadow: <BoxShadow>[_softShadow(t)],
          ),
          child: Row(
            children: <Widget>[
              if (_pdfBusy)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(t.highlight),
                  ),
                ),
              if (_pdfBusy) const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  key: const Key('calendar_pdf_status_text'),
                  style: TextStyle(
                    color: error ? t.extras.modalText : t.secondaryText,
                    fontFamily: 'Outfit',
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, ThemeTokens t) {
    final TextStyle titleStyle =
        Theme.of(context).textTheme.titleLarge?.copyWith(
          color: t.extras.modalText,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ) ??
        const TextStyle(
          color: Colors.white,
          fontFamily: 'Outfit',
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        );
    return Container(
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
                border: Border.all(color: t.extras.modalBorder),
                boxShadow: <BoxShadow>[_softShadow(t)],
              ),
              child: Icon(
                Icons.calendar_month_outlined,
                size: 17,
                color: t.accentStrong,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(_s.goToDate, style: titleStyle)),
          SizedBox(
            width: MemoriaGeometry.modalCloseHit,
            height: MemoriaGeometry.modalCloseHit,
            child: Semantics(
              button: true,
              label: _s.close,
              child: ExcludeSemantics(
                child: IconButton(
                  key: const Key('calendar_close'),
                  padding: EdgeInsets.zero,
                  tooltip: _s.close,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: t.foreground,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _calendarBody(BuildContext context, ThemeTokens t) {
    final int firstWeekday = _month.weekday - 1;
    final int daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final int cells = ((firstWeekday + daysInMonth) / 7).ceil() * 7;
    final DateTime today = now();
    final DateTime todayMidnight = DateTime(today.year, today.month, today.day);
    final bool currentMonth =
        _month.year == today.year && _month.month == today.month;
    final List<String> weekdayLabels =
        DateLabels.weekdays[widget.language] ?? DateLabels.weekdays['en']!;
    final MaterialLocalizations loc = MaterialLocalizations.of(context);
    final TextStyle monthStyle =
        Theme.of(context).textTheme.titleLarge?.copyWith(
          color: t.dateText,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ) ??
        const TextStyle(
          color: Colors.white,
          fontFamily: 'Outfit',
          fontSize: 18,
          fontWeight: FontWeight.w700,
        );

    return <Widget>[
      Row(
        children: <Widget>[
          _arrowButton(
            t,
            key: const Key('calendar_prev_month'),
            icon: Icons.chevron_left_rounded,
            label: loc.previousPageTooltip,
            onPressed: () => _shiftMonth(-1),
          ),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: MemoriaGeometry.minimumTouchTarget,
              ),
              child: InkWell(
                key: const Key('calendar_month_title'),
                borderRadius: BorderRadius.circular(
                  MemoriaGeometry.modalRadiusCompact * .5,
                ),
                onTap: _openYearPicker,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: <Widget>[
                      Text(
                        '${DateLabels.monthName(_month.month, widget.language)} ${_month.year}',
                        textAlign: TextAlign.center,
                        style: monthStyle,
                      ),
                      const SizedBox(height: 2),
                      if (_monthNotes > 0)
                        Text(
                          _s.totalMemories(_monthNotes),
                          style: TextStyle(
                            color: t.secondaryText,
                            fontFamily: 'Outfit',
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _arrowButton(
            t,
            key: const Key('calendar_next_month'),
            icon: Icons.chevron_right_rounded,
            label: loc.nextPageTooltip,
            onPressed: () => _shiftMonth(1),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Row(
        children: <Widget>[
          for (int index = 0; index < weekdayLabels.length; index++)
            Expanded(
              child: Center(
                child: Text(
                  weekdayLabels[index].toUpperCase(),
                  style: TextStyle(
                    // accentEdge dekoratif kenar içindir; metinde foreground
                    // kullanılır (glass 2.78:1 → 5.06:1).
                    color: index >= 5 ? t.foreground : t.secondaryText,
                    fontFamily: 'Outfit',
                    fontSize: 11,
                    fontWeight: index >= 5 ? FontWeight.w700 : FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 4),
      _animatedGrid(
        context,
        GridView.builder(
          key: const Key('calendar_month_grid'),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisExtent: 46,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
          ),
          itemCount: cells,
          itemBuilder: (BuildContext context, int index) {
            final int day = index - firstWeekday + 1;
            if (day < 1 || day > daysInMonth) {
              return const SizedBox.shrink();
            }
            final DateTime date = DateTime(_month.year, _month.month, day);
            final String key = JournalDateUtils.key(date);
            final List<JournalEntry> dayEntries =
                widget.entries[key] ?? const <JournalEntry>[];
            final int count = dayEntries.length;
            final bool hasNotes = count > 0;
            final bool hasPhoto = dayEntries.any(
              (JournalEntry e) => e.image != null,
            );
            final bool selected = key == widget.selectedDateKey;
            final bool isToday = date.isAtSameMomentAs(todayMidnight);
            final bool isWeekend = date.weekday >= DateTime.saturday;
            final bool isFuture =
                currentMonth &&
                date.isAfter(todayMidnight) &&
                !hasNotes &&
                !isToday;
            return _dayCell(
              t: t,
              key: key,
              day: day,
              date: date,
              count: count,
              hasNotes: hasNotes,
              hasPhoto: hasPhoto,
              selected: selected,
              isToday: isToday,
              isWeekend: isWeekend,
              isFuture: isFuture,
            );
          },
        ),
      ),
      const SizedBox(height: 6),
      Text(
        _s.calendarHint,
        key: const Key('calendar_nav_hint'),
        textAlign: TextAlign.center,
        style: TextStyle(
          color: t.secondaryText,
          fontFamily: 'Outfit',
          fontSize: 11,
          height: 1.4,
        ),
      ),
      const SizedBox(height: 8),
      _footer(t),
    ];
  }

  Widget _dayCell({
    required ThemeTokens t,
    required String key,
    required int day,
    required DateTime date,
    required int count,
    required bool hasNotes,
    required bool hasPhoto,
    required bool selected,
    required bool isToday,
    required bool isWeekend,
    required bool isFuture,
  }) {
    final Color accent = t.highlight;
    final Color indicatorColor = selected
        ? _selectedTextColor(t)
        : t.foreground;

    Color background = Colors.transparent;
    Color? borderColor;
    double borderWidth = 1;
    List<BoxShadow>? shadows;

    if (selected) {
      background = accent.withValues(alpha: t.id == 'dim' ? .25 : .18);
      borderColor = t.accentStrong.withValues(alpha: .9);
      borderWidth = 1.5;
      shadows = <BoxShadow>[
        _softShadow(t),
        BoxShadow(
          color: accent.withValues(alpha: .12),
          blurRadius: 8,
          spreadRadius: 2,
        ),
      ];
    } else if (count >= 4) {
      background = accent.withValues(alpha: .14);
      borderColor = accent.withValues(alpha: .55);
      borderWidth = 1.5;
      shadows = <BoxShadow>[
        _softShadow(t),
        BoxShadow(color: accent.withValues(alpha: .16), blurRadius: 10),
      ];
    } else if (count >= 2) {
      background = accent.withValues(alpha: .10);
      borderColor = accent.withValues(alpha: .42);
      shadows = <BoxShadow>[
        _softShadow(t),
        BoxShadow(color: accent.withValues(alpha: .14), blurRadius: 6),
      ];
    } else if (hasNotes) {
      background = accent.withValues(alpha: .07);
      borderColor = accent.withValues(alpha: .30);
    } else if (isToday) {
      background = accent.withValues(alpha: .06);
      borderColor = accent.withValues(alpha: .45);
    } else if (isWeekend) {
      background = accent.withValues(alpha: .04);
      borderColor = accent.withValues(alpha: .16);
    }

    Color textColor = t.dateText;
    if (selected) {
      textColor = _selectedTextColor(t);
    } else if (isToday) {
      textColor = t.foreground;
    } else if (hasNotes) {
      textColor = t.dateText;
    } else if (isWeekend) {
      textColor = t.foreground;
    }

    final List<String> ariaParts = <String>[
      '$day',
      DateLabels.monthName(_month.month, widget.language),
      '${_month.year}',
      if (isToday) _s.today,
      if (selected) _s.calendarSelected,
      if (hasNotes) _s.calendarDayNoteCount(count),
      if (hasPhoto) _s.calendarPhotoLabel,
    ];

    return Semantics(
      label: ariaParts.join(', '),
      selected: selected,
      button: true,
      container: true,
      child: GestureDetector(
        key: Key('calendar_day_$key'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          // Vite `swipedRef`: kaydırmadan hemen sonraki gün dokunuşu yok sayılır.
          if (_tapSuppressed) return;
          MemoriaFeedback.light();
          widget.onSelected(key);
        },
        // Vite `aria-label` yalnızca üretilen etikettir; görsel metnin
        // semantik facilere eklenmesini engelle (aynı gün two kez okunmasın).
        child: ExcludeSemantics(
          child: Opacity(
            opacity: isFuture ? (isWeekend ? .9 : .84) : 1,
            child: Container(
              key: Key('calendar_cell_$key'),
              width: double.infinity,
              constraints: const BoxConstraints(
                minHeight: MemoriaGeometry.minimumTouchTarget,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(14),
                border: borderColor == null
                    ? null
                    : Border.all(color: borderColor, width: borderWidth),
                boxShadow: shadows,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        '$day',
                        style: TextStyle(
                          color: textColor,
                          fontFamily: 'Outfit',
                          fontSize: 14,
                          fontWeight: selected || isToday || hasNotes
                              ? FontWeight.w700
                              : (isWeekend ? FontWeight.w600 : FontWeight.w500),
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      SizedBox(
                        height: 7,
                        child: _countIndicator(key, count, indicatorColor),
                      ),
                    ],
                  ),
                  if (hasPhoto)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: ExcludeSemantics(
                        child: Icon(
                          Icons.photo_camera,
                          key: Key('calendar_photo_badge_$key'),
                          size: 9,
                          color: indicatorColor,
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

  Widget _countIndicator(String key, int count, Color color) {
    if (count >= 4) {
      return Text(
        '✦',
        key: Key('calendar_indicator_many_$key'),
        style: TextStyle(
          color: color,
          fontFamily: 'Outfit',
          fontSize: 9,
          height: 1,
        ),
      );
    }
    if (count >= 2) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          _dot(Key('calendar_indicator_two_0_$key'), 4, color, 1),
          const SizedBox(width: 2.5),
          _dot(Key('calendar_indicator_two_1_$key'), 4, color, .7),
        ],
      );
    }
    if (count == 1) {
      return _dot(Key('calendar_indicator_one_$key'), 4.5, color, 1);
    }
    return const SizedBox.shrink();
  }

  Widget _dot(Key key, double size, Color color, double opacity) => Container(
    key: key,
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: opacity),
      shape: BoxShape.circle,
    ),
  );

  /// Seçili gün / gösterge dolgusunun üzerinde kontrastı garanti edilen yazı.
  Color _selectedTextColor(ThemeTokens t) =>
      ThemeAccents.accessibleAccentFill(t.id).color;

  Widget _footer(ThemeTokens t) {
    final List<Widget> buttons = <Widget>[
      Expanded(
        child: _footerButton(
          t,
          key: const Key('calendar_month_summary'),
          icon: Icons.view_agenda_outlined,
          label: _s.monthSummary,
          onPressed: () {
            widget.onSelected(
              JournalDateUtils.key(DateTime(_month.year, _month.month, 1)),
            );
            widget.onMonthSummary?.call();
          },
        ),
      ),
    ];
    if (widget.onExportPdf != null) {
      buttons
        ..add(const SizedBox(width: 8))
        ..add(Expanded(child: _pdfFooterButton(t)));
    }
    buttons
      ..add(const SizedBox(width: 8))
      ..add(
        Expanded(
          child: _footerButton(
            t,
            key: const Key('calendar_today'),
            icon: Icons.today_outlined,
            label: _s.todayBtn,
            onPressed: _selectToday,
          ),
        ),
      );
    return Row(children: buttons);
  }

  Widget _pdfFooterButton(ThemeTokens t) {
    final String label = _pdfBusy
        ? _s.pdfPreparing
        : _s.calendarPdfLabel(_shortMonthName);
    return Semantics(
      button: true,
      enabled: !_pdfBusy,
      label: label,
      child: Material(
        color: t.entryBg.withValues(alpha: _pdfBusy ? .7 : 1),
        borderRadius: BorderRadius.circular(
          MemoriaGeometry.modalRadiusCompact * .6,
        ),
        elevation: 0,
        child: InkWell(
          key: const Key('calendar_pdf_export'),
          borderRadius: BorderRadius.circular(
            MemoriaGeometry.modalRadiusCompact * .6,
          ),
          onTap: _pdfBusy ? null : _handleExportPdf,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: MemoriaGeometry.minimumTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(
                MemoriaGeometry.modalRadiusCompact * .6,
              ),
              border: Border.all(color: t.extras.cardHeaderBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (_pdfBusy)
                  SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(t.highlight),
                    ),
                  )
                else
                  Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 15,
                    color: t.highlight,
                  ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    key: const Key('calendar_pdf_button_label'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.entryText,
                      fontFamily: 'Outfit',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _yearGrid(BuildContext context, ThemeTokens t) {
    final List<int> years = <int>[
      for (int y = _decadeStart; y < _decadeStart + 12; y++) y,
    ];
    final int currentYear = now().year;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            _arrowButton(
              t,
              key: const Key('calendar_prev_decade'),
              icon: Icons.chevron_left_rounded,
              onPressed: () => setState(() => _decadeStart -= 12),
            ),
            Expanded(
              child: Text(
                '$_decadeStart – ${_decadeStart + 11}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: t.dateText,
                  fontFamily: 'Outfit',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _arrowButton(
              t,
              key: const Key('calendar_next_decade'),
              icon: Icons.chevron_right_rounded,
              onPressed: () => setState(() => _decadeStart += 12),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          _s.selectYear,
          style: TextStyle(
            color: t.secondaryText,
            fontFamily: 'Outfit',
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 8),
        _animatedGrid(
          context,
          GridView.builder(
            key: const Key('calendar_year_grid'),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisExtent: 44,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: years.length,
            itemBuilder: (BuildContext context, int index) {
              final int year = years[index];
              final bool selected = year == _month.year;
              final bool current = year == currentYear;
              final Color borderColor = selected
                  ? t.accentStrong
                  : (current ? t.accentBorder : t.navBorder);
              final Color background = selected
                  ? t.accentSoft
                  : (current ? t.entryBg : Colors.transparent);
              final String label =
                  '$year'
                  '${current ? ', ${_s.calendarCurrentYear}' : ''}'
                  '${selected ? ', ${_s.calendarSelected}' : ''}';
              return Semantics(
                label: label,
                selected: selected,
                button: true,
                container: true,
                // Vite `aria-label` yalnızca üretilen etikettir; görsel yıl
                // metninin semantik facilere eklenmesini engelle.
                child: ExcludeSemantics(
                  child: Container(
                    key: Key('calendar_year_cell_$year'),
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(
                        MemoriaGeometry.modalRadiusCompact * .6,
                      ),
                      border: Border.all(
                        color: borderColor,
                        width: selected ? 1.5 : 1,
                      ),
                      boxShadow: selected
                          ? <BoxShadow>[
                              BoxShadow(
                                color: t.highlight.withValues(alpha: .12),
                                blurRadius: 6,
                                spreadRadius: 2,
                              ),
                              _softShadow(t),
                            ]
                          : null,
                    ),
                    child: InkWell(
                      key: Key('calendar_year_$year'),
                      borderRadius: BorderRadius.circular(
                        MemoriaGeometry.modalRadiusCompact * .6,
                      ),
                      onTap: () => _selectYear(year),
                      child: Center(
                        child: Text(
                          '$year',
                          style: TextStyle(
                            color: selected
                                ? t.accentStrong
                                : t.extras.modalText,
                            fontFamily: 'Outfit',
                            fontSize: 14,
                            fontWeight: selected
                                ? FontWeight.w700
                                : (current ? FontWeight.w600 : FontWeight.w500),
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
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('calendar_back_to_month'),
            onPressed: _closeYearPicker,
            icon: Icon(Icons.arrow_back_rounded, size: 16, color: t.highlight),
            label: Text(
              DateLabels.monthName(_month.month, widget.language),
              style: TextStyle(
                color: t.highlight,
                fontFamily: 'Outfit',
                fontSize: 13,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _arrowButton(
    ThemeTokens t, {
    required Key key,
    required IconData icon,
    required VoidCallback onPressed,
    String? label,
  }) {
    final String tooltip =
        label ??
        (key == const Key('calendar_prev_month') ||
                key == const Key('calendar_prev_decade')
            ? MaterialLocalizations.of(context).previousPageTooltip
            : MaterialLocalizations.of(context).nextPageTooltip);
    return SizedBox(
      width: MemoriaGeometry.minimumTouchTarget,
      height: MemoriaGeometry.minimumTouchTarget,
      child: Semantics(
        button: true,
        label: tooltip,
        child: ExcludeSemantics(
          child: IconButton(
            key: key,
            padding: EdgeInsets.zero,
            tooltip: tooltip,
            onPressed: onPressed,
            icon: Icon(icon, color: t.foreground, size: 22),
          ),
        ),
      ),
    );
  }

  Widget _footerButton(
    ThemeTokens t, {
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: t.entryBg,
        borderRadius: BorderRadius.circular(
          MemoriaGeometry.modalRadiusCompact * .6,
        ),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(
            MemoriaGeometry.modalRadiusCompact * .6,
          ),
          onTap: onPressed,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: MemoriaGeometry.minimumTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(
                MemoriaGeometry.modalRadiusCompact * .6,
              ),
              border: Border.all(color: t.extras.cardHeaderBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, size: 15, color: t.highlight),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.entryText,
                      fontFamily: 'Outfit',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Hafta sonu/gün metinleri accentEdge yerine AA-safe foreground token'ını kullanır.
