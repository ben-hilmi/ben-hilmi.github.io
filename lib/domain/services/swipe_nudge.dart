import 'dart:async';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../../core/i18n/app_locale.dart';
import '../../core/i18n/locale_row.dart';

/// Vite `useSwipeNudge.js` birebir Dart portu.
///
/// Rehber her açılışta tam bir oynatma hakkı verir; `requestNudge()` yalnızca
/// rehber kapanırken çağrılır. İpucu, kilitli/düzenleme/odak/paylaşım gibi
/// durumlarda ertelenir veya iptal edilir. Kaydırmanın kendisi asla engellenmez;
/// yalnızca ipucu kapatılır (Vite `AppPhoneShell.onPointerDown` davranışı).
class SwipeNudge {
  SwipeNudge({
    bool reduceMotion = false,
    void Function()? onStart,
    void Function()? onStop,
  }) : _reduceMotion = reduceMotion,
       _onStart = onStart,
       _onStop = onStop;

  static const Duration startDelay = Duration(milliseconds: 900);
  static const Duration visibleDuration = Duration(milliseconds: 7600);
  static const Duration duration = visibleDuration;

  final void Function()? _onStart;
  final void Function()? _onStop;

  final ValueNotifier<bool> isNudging = ValueNotifier<bool>(false);

  /// 0..1 aralığında 7.6 saniyelik görsel zaman çizelgesi.
  final ValueNotifier<double> progress = ValueNotifier<double>(0);

  Timer? _startTimer;
  Timer? _visibleTimer;

  bool _onboardingOpen = false;
  bool _locked = false;
  bool _focused = false;
  bool _hidden = false;
  bool _dayView = true;
  bool _reduceMotion;

  bool _consumed = false;
  bool _requested = false;

  bool get consumed => _consumed;
  bool get hasPendingRequest => _requested && !isNudging.value;
  bool get canPlay =>
      !_onboardingOpen &&
      !_locked &&
      !_focused &&
      !_hidden &&
      _dayView &&
      !_reduceMotion;

  /// Rehber açıldığında bir önceki hakkı sıfırlar ve aktif ipucunu kapatır.
  void setOnboardingOpen(bool open) {
    if (open) {
      _onboardingOpen = true;
      _consumed = false;
      markAsSeen();
      return;
    }
    _onboardingOpen = false;
    _armOrCancel();
  }

  void setLocked(bool locked) {
    if (_locked == locked) return;
    _locked = locked;
    if (locked && isNudging.value) {
      markAsSeen();
      return;
    }
    _armOrCancel();
  }

  void setFocused(bool focused) {
    if (_focused == focused) return;
    _focused = focused;
    if (focused && isNudging.value) {
      markAsSeen();
      return;
    }
    _armOrCancel();
  }

  void setHidden(bool hidden) {
    if (_hidden == hidden) return;
    _hidden = hidden;
    if (hidden) {
      markAsSeen();
      return;
    }
    _armOrCancel();
  }

  void setView({required bool dayView}) {
    if (_dayView == dayView) return;
    _dayView = dayView;
    if (!dayView) {
      markAsSeen();
      return;
    }
    _armOrCancel();
  }

  void setReducedMotion(bool reduceMotion) {
    if (_reduceMotion == reduceMotion) return;
    _reduceMotion = reduceMotion;
    if (reduceMotion) {
      markAsSeen();
      return;
    }
    _armOrCancel();
  }

  /// Vite `requestNudge`: yalnızca açık rehberden gelir ve tek kullanımlıktır.
  /// Hareket azaltma açıksa hak tüketilir fakat animasyon oynatılmaz.
  bool requestNudge() {
    if (!_onboardingOpen || _consumed) return false;
    _consumed = true;
    if (_reduceMotion) return false;
    _requested = true;
    _armOrCancel();
    return true;
  }

  void _armOrCancel() {
    _startTimer?.cancel();
    _startTimer = null;
    if (!_requested || isNudging.value || !canPlay) return;
    _startTimer = Timer(startDelay, () {
      _startTimer = null;
      if (!_requested || !canPlay) return;
      _start();
    });
  }

  void _start() {
    _requested = false;
    isNudging.value = true;
    progress.value = 0;
    _onStart?.call();
    _visibleTimer?.cancel();
    _visibleTimer = Timer(visibleDuration, markAsSeen);
  }

  /// Vite `markAsSeen`: bekleyen zamanlayıcıları temizler, ipucunu kapatır.
  /// `consumed` bilinçli olarak korunur; aynı rehber ziyareti tekrar oynatmaz.
  void markAsSeen() {
    _startTimer?.cancel();
    _visibleTimer?.cancel();
    _startTimer = null;
    _visibleTimer = null;
    _requested = false;
    if (isNudging.value) _onStop?.call();
    isNudging.value = false;
    progress.value = 0;
  }

  /// Vite `onUserInteraction`: gesture tamamlandığında (up/cancel) ipucu kapanır,
  /// kaydırma boyunca hayalet yıl etiketleri görünür kalır.
  void onUserInteraction() => markAsSeen();

  void dispose() {
    markAsSeen();
    isNudging.dispose();
    progress.dispose();
  }
}

/// Vite `animations.css` + `gestures.css` anahtar karelerinin saf Dart karşılığı.
abstract final class SwipeNudgeVisual {
  static const Duration duration = SwipeNudge.visibleDuration;

  static const List<double> _cardStops = <double>[
    0,
    .05,
    .12,
    .16,
    .22,
    .27,
    .34,
    .38,
    .44,
    .52,
    .59,
    .63,
    .69,
    .74,
    .81,
    .85,
    .92,
    1,
  ];
  static const List<double> _cardX = <double>[
    0,
    0,
    22,
    22,
    0,
    0,
    -22,
    -22,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
  ];
  static const List<double> _cardY = <double>[
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    -18,
    -18,
    0,
    0,
    18,
    18,
    0,
    0,
  ];

  static Offset cardOffset(double progress) => Offset(
    _sample(_cardStops, _cardX, progress),
    _sample(_cardStops, _cardY, progress),
  );

  static double handOpacity(double progress) =>
      _window(progress, .06, .19) ??
      _window(progress, .29, .41) ??
      _window(progress, .54, .66) ??
      _window(progress, .76, .91) ??
      0;

  static double captionOpacity(
    double progress, {
    required double start,
    required double end,
  }) => _window(progress, start, end) ?? 0;

  /// Alt hayaletteki geçmiş yıl etiketi (Vite `swipeGuidePastDate`).
  static double pastReveal(double progress) => _window(progress, .81, .85) ?? 0;

  /// Üst hayaletteki gelecek yıl etiketi (Vite `swipeGuideFutureDate`).
  static double futureReveal(double progress) =>
      _window(progress, .59, .63) ?? 0;

  /// TR/EN metinleri Vite z120 ile birebir; diğer 5 dil uygulama içi
  /// tutarlılık için `DaySwipeHintCopy` ile aynı terimlerden türetilmiştir.
  static const List<LocaleRow> _captionRows = <LocaleRow>[
    LocaleRow(
      'right',
      'Önceki gün',
      'Previous day',
      'Vorheriger Tag',
      '前日',
      '이전 날',
      '上一天',
      'Dia anterior',
    ),
    LocaleRow(
      'left',
      'Sonraki gün',
      'Next day',
      'Nächster Tag',
      '翌日',
      '다음 날',
      '下一天',
      'Próximo dia',
    ),
    LocaleRow(
      'up',
      'Gelecek yıl, aynı tarih',
      'Next year, same date',
      'Nächstes Jahr, gleiches Datum',
      '来年も同じ日に',
      '내년, 같은 날',
      '明年，同一天',
      'Próximo ano, mesma data',
    ),
    LocaleRow(
      'down',
      'Geçen yıl, aynı tarih',
      'Last year, same date',
      'Letztes Jahr, gleiches Datum',
      '去年も同じ日に',
      '지난해, 같은 날',
      '去年，同一天',
      'Ano passado, mesma data',
    ),
  ];

  static String caption(String language, SwipeNudgeCaption caption) {
    final LocaleRow row = _captionRows.firstWhere(
      (LocaleRow r) => r.key == caption.name,
    );
    return row.values[AppLocale.index(language)];
  }

  static double _sample(List<double> stops, List<double> values, double p) {
    if (p <= stops.first) return values.first;
    if (p >= stops.last) return values.last;
    for (int i = 1; i < stops.length; i++) {
      if (p > stops[i]) continue;
      final double a = stops[i - 1];
      final double b = stops[i];
      final double t = b == a ? 0 : (p - a) / (b - a);
      return values[i - 1] + (values[i] - values[i - 1]) * t;
    }
    return values.last;
  }

  /// Vite anahtar kareleri: başlangıç/bitişte 0, aralık içinde 1, kenarlarda
  /// kısa bir geçiş (opacity 0 → .92 → 0).
  static double? _window(double p, double start, double end) {
    const double fade = .02;
    if (p < start || p > end) return null;
    if (p < start + fade) return .92 * ((p - start) / fade);
    if (p > end - fade) return .92 * ((end - p) / fade);
    return .92;
  }
}

enum SwipeNudgeCaption { right, left, up, down }
