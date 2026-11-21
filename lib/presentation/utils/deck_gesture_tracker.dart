import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

import '../../core/utils/swipe_threshold.dart';

/// Keeps the first clear direction of a pointer until it lifts or cancels.
class DeckGestureTracker {
  DeckGestureTracker({
    required this.isFullCardArmed,
    required this.isDayHintVisible,
    required this.onUserInteraction,
    required this.onFullCardIntercept,
    required this.onDismissDayHint,
    required this.onVerticalSwipe,
    this.onVerticalDrag,
  });

  final bool Function() isFullCardArmed;
  final bool Function() isDayHintVisible;
  final VoidCallback onUserInteraction;
  final void Function({required bool next}) onFullCardIntercept;
  final VoidCallback onDismissDayHint;
  final void Function(SwipeDirection direction) onVerticalSwipe;

  /// Null ends a preview without changing the selected date.
  final void Function(double? dy)? onVerticalDrag;

  int? _pointer;
  Offset _start = Offset.zero;
  Offset _delta = Offset.zero;
  SwipeAxis? _axis;
  bool _adArmedAtStart = false;
  bool _adIntercepted = false;
  bool _listScrolling = false;

  double get verticalDelta => _delta.dy;

  void markHorizontalScrollInProgress() {
    debugPrint('DECK_HORIZONTAL:  ');
    if (_pointer == null || _axis == SwipeAxis.horizontal || _listScrolling) {
      return;
    }
    if (_axis == SwipeAxis.vertical) onVerticalDrag?.call(null);
    _axis = SwipeAxis.horizontal;
  }

  void markVerticalScrollInProgress({
    required double dy,
    required double extentBefore,
    required double extentAfter,
  }) {
    if (_pointer == null || _axis == SwipeAxis.horizontal || _listScrolling) {
      return;
    }
    final bool canScroll = dy < 0
        ? extentAfter > 1
        : dy > 0 && extentBefore > 1;
    if (!canScroll) return;
    _listScrolling = true;
    if (_axis == SwipeAxis.vertical) onVerticalDrag?.call(null);
  }

  void down(PointerDownEvent event) {
    debugPrint('DECK_DOWN:   ');
    onUserInteraction();
    if (_pointer != null || event.buttons != kPrimaryButton) return;
    _pointer = event.pointer;
    _start = event.position;
    _adArmedAtStart = isFullCardArmed();
  }

  void move(PointerMoveEvent event) {
    debugPrint('DECK_MOVE:     ');
    if (event.pointer != _pointer || _listScrolling || _adIntercepted) return;
    _delta = event.position - _start;
    final double x = _delta.dx.abs();
    final double y = _delta.dy.abs();
    if (_axis == null) {
      final double distance = math.max(x, y);
      if (distance < SwipeThreshold.slop ||
          (x - y).abs() < math.max(4, distance * .2)) {
        return;
      }
      _axis = x > y ? SwipeAxis.horizontal : SwipeAxis.vertical;
    }

    if (_axis == SwipeAxis.vertical) {
      onVerticalDrag?.call(_delta.dy);
      return;
    }
    if (x >= 12 && isDayHintVisible()) onDismissDayHint();
    if (x >= SwipeThreshold.notch && _adArmedAtStart && isFullCardArmed()) {
      _adIntercepted = true;
      onFullCardIntercept(next: _delta.dx < 0);
    }
  }

  void up(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    final bool vertical = _axis == SwipeAxis.vertical && !_listScrolling;
    final SwipeDirection? direction = vertical
        ? SwipeThreshold.resolve(SwipeAxis.vertical, 0, _delta.dy)
        : null;
    _reset();
    if (direction != null) {
      onVerticalSwipe(direction);
    } else if (vertical) {
      onVerticalDrag?.call(null);
    }
  }

  void cancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    final bool hadPreview = _axis == SwipeAxis.vertical && !_listScrolling;
    _reset();
    if (hadPreview) onVerticalDrag?.call(null);
  }

  void _reset() {
    _pointer = null;
    _delta = Offset.zero;
    _axis = null;
    _adArmedAtStart = false;
    _adIntercepted = false;
    _listScrolling = false;
  }
}
