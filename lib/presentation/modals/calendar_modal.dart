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
import '../widgets/memoria_close_button.dart';

part 'calendar/calendar_chrome.dart';
part 'calendar/calendar_grid.dart';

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
    this.embedded = false,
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

  /// The persistent calendar follows the journal and has no close button.
  final bool embedded;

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
  void didUpdateWidget(covariant CalendarModal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.embedded ||
        widget.selectedDateKey == oldWidget.selectedDateKey) {
      return;
    }
    final DateTime selected = JournalDateUtils.parse(widget.selectedDateKey);
    final DateTime month = DateTime(selected.year, selected.month);
    if (month == _month && !_yearPicker) return;
    _slideDir = month.isBefore(_month)
        ? _CalendarSlide.prev
        : _CalendarSlide.next;
    _month = month;
    _decadeStart = (selected.year ~/ 12) * 12;
    _yearPicker = false;
    _replayGridAnimation();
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
    if (!widget.embedded && absY > 45 && absY > absX * 1.2) {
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

  void _shiftDecade(int count) => setState(() => _decadeStart += count);
}

// Hafta sonu/gün metinleri accentEdge yerine AA-safe foreground token'ını kullanır.
