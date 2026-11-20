import 'package:flutter/gestures.dart';

import '../../core/utils/swipe_threshold.dart';

/// Ham pointer olaylarından üretilen deck kararları.
///
/// Flutter gesture arenasına girilmez; `PageView` ve not `ListView` kendi
/// gesture'larını korur. Vite `AppPhoneShell` + `useCardSwiper` davranışındaki
/// üç yan etki burada tek bir saf durum makinesinde toplanır:
/// 1) kök pointer ipucunu kapatır,
/// 2) tam kart reklamı hazırsa yatay gezinme PageView'a bırakılmaz,
/// 3) dikey kaydırma yıl değiştirir.
class DeckGestureTracker {
  DeckGestureTracker({
    required this.isFullCardArmed,
    required this.isDayHintVisible,
    required this.onUserInteraction,
    required this.onFullCardIntercept,
    required this.onDismissDayHint,
    required this.onVerticalSwipe,
  });

  final bool Function() isFullCardArmed;
  final bool Function() isDayHintVisible;
  final void Function() onUserInteraction;
  final void Function({required bool next}) onFullCardIntercept;
  final void Function() onDismissDayHint;
  final void Function(SwipeDirection direction) onVerticalSwipe;

  int? _activePointer;
  double? _pointerStartX;
  double? _pointerStartY;
  double? _pointerLastY;

  int? _adPointer;
  double? _adStartX;
  double? _adStartY;
  bool _adInterceptTriggered = false;

  bool _verticalScrollInProgress = false;

  /// Aktif pointer'ın dikey yer değiştirmesi (bitiş - başlangıç).
  ///
  /// Pozitif değer parmağın aşağı, negatif değer yukarı hareket ettiğini
  /// gösterir. Not listesi sınır bilgisiyle birlikte kullanılır.
  double get verticalDelta {
    final double? start = _pointerStartY;
    final double? last = _pointerLastY;
    if (start == null || last == null) return 0;
    return last - start;
  }

  /// Not listesi bu yönde gerçekten kayabiliyorsa yıl geçişi iptal edilir.
  ///
  /// Vite `useCardSwiper` yalnızca `.entries-container` kaydırılabilir ve
  /// ilgili sınırda değilse `mode = 'scroll'` seçer. İçerik sığıyorsa ya da
  /// parmak sınır dışına doğru gidiyorsa dikey hareket yıl kaydırmasıdır.
  void markVerticalScrollInProgress({
    required double dy,
    required double extentBefore,
    required double extentAfter,
  }) {
    if (dy == 0) return;
    final bool canScroll = dy < 0 ? extentAfter > 1 : extentBefore > 1;
    if (canScroll) _verticalScrollInProgress = true;
  }

  void down(PointerDownEvent event) {
    onUserInteraction();
    if (_activePointer != null) return;
    _activePointer = event.pointer;
    _pointerStartX = event.localPosition.dx;
    _pointerStartY = event.localPosition.dy;
    _pointerLastY = event.localPosition.dy;
    _verticalScrollInProgress = false;
    if (isFullCardArmed()) {
      _adPointer = event.pointer;
      _adStartX = event.localPosition.dx;
      _adStartY = event.localPosition.dy;
      _adInterceptTriggered = false;
    }
  }

  void move(PointerMoveEvent event) {
    if (event.pointer != _activePointer) return;
    _pointerLastY = event.localPosition.dy;

    if (event.pointer == _adPointer &&
        !_adInterceptTriggered &&
        isFullCardArmed()) {
      final double dx = event.localPosition.dx - (_adStartX ?? 0);
      final double dy = event.localPosition.dy - (_adStartY ?? 0);
      if (SwipeThreshold.isIntentionalSwipe(SwipeAxis.horizontal, dx, dy) &&
          dx.abs() >= SwipeThreshold.notch) {
        _adInterceptTriggered = true;
        onFullCardIntercept(next: dx < 0);
      }
    }

    if (!isDayHintVisible()) return;
    final double hintDx =
        (event.localPosition.dx - (_pointerStartX ?? 0)).abs();
    final double hintDy =
        (event.localPosition.dy - (_pointerStartY ?? 0)).abs();
    if (hintDx >= 12 && hintDx > hintDy) onDismissDayHint();
  }

  void up(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    final double? startY = _pointerStartY;
    final double? endY = _pointerLastY;
    final double? startX = _pointerStartX;
    final bool intercepted = _adInterceptTriggered;
    _reset();

    if (intercepted || startY == null || endY == null || startX == null) {
      return;
    }
    if (_verticalScrollInProgress) return;

    final double dy = endY - startY;
    final double dx = (event.localPosition.dx - startX).abs();
    if (dy.abs() < dx * 1.5) return;
    final SwipeDirection? direction = SwipeThreshold.resolve(
      SwipeAxis.vertical,
      0,
      dy,
    );
    if (direction != null) onVerticalSwipe(direction);
  }

  void cancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    _reset();
  }

  void _reset() {
    _activePointer = null;
    _pointerStartY = null;
    _pointerLastY = null;
    _pointerStartX = null;
    if (_adPointer != null) {
      _adPointer = null;
      _adStartX = null;
      _adStartY = null;
      _adInterceptTriggered = false;
    }
  }
}
