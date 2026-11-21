import 'dart:math' as math;

import 'package:flutter/gestures.dart';

import '../../core/utils/swipe_threshold.dart';

/// One pointer and one axis drive the deck for the life of a swipe.
class DeckGestureTracker {
  DeckGestureTracker({
    required this.canScrollEntries,
    required this.onUserInteraction,
    required this.onDrag,
    required this.onSwipe,
    required this.onHorizontalDrag,
  });

  final bool Function(double dy) canScrollEntries;
  final void Function() onUserInteraction;
  final void Function(Offset? drag) onDrag;
  final void Function(SwipeAxis axis, SwipeDirection direction) onSwipe;
  final void Function() onHorizontalDrag;

  int? _pointer;
  int? _entriesPointer;
  int? _excludedPointer;
  Offset _start = Offset.zero;
  Offset _drag = Offset.zero;
  SwipeAxis? _axis;
  bool _listScrolling = false;
  bool _overEntries = false;

  void excludePointer(int pointer) => _excludedPointer = pointer;
  void startOnEntries(int pointer) => _entriesPointer = pointer;

  void down(PointerDownEvent event) {
    final bool excluded = _excludedPointer == event.pointer;
    final bool overEntries = _entriesPointer == event.pointer;
    if (excluded) _excludedPointer = null;
    if (overEntries) _entriesPointer = null;
    if (_pointer != null || excluded || event.buttons != kPrimaryButton) return;
    _overEntries = overEntries;
    _pointer = event.pointer;
    _start = event.position;
  }

  void move(PointerMoveEvent event) {
    if (event.pointer != _pointer || _listScrolling) return;
    final Offset delta = event.position - _start;
    if (_axis == null) {
      final double x = delta.dx.abs();
      final double y = delta.dy.abs();
      final double distance = math.max(x, y);
      if (distance <= SwipeThreshold.slop ||
          (x - y).abs() < math.max(4, distance * .2)) {
        return;
      }
      _axis = x > y ? SwipeAxis.horizontal : SwipeAxis.vertical;
      if (_axis == SwipeAxis.vertical &&
          _overEntries &&
          canScrollEntries(delta.dy)) {
        _listScrolling = true;
        return;
      }
    }
    _drag = _axis == SwipeAxis.horizontal
        ? Offset(delta.dx, 0)
        : Offset(0, delta.dy);
    if (_drag.dx.abs() >= 12) onHorizontalDrag();
    onDrag(_drag);
  }

  void up(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    final SwipeAxis? axis = _axis;
    final Offset drag = _drag;
    final bool trackedDrag = axis != null && !_listScrolling;
    reset();
    onUserInteraction();
    if (!trackedDrag) return;

    final SwipeDirection? direction = SwipeThreshold.resolve(
      axis,
      drag.dx,
      drag.dy,
    );
    if (direction != null && drag.distance > SwipeThreshold.notch) {
      onSwipe(axis, direction);
    } else {
      onDrag(null);
    }
  }

  void cancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    final bool trackedDrag = _axis != null && !_listScrolling;
    reset();
    onUserInteraction();
    if (trackedDrag) onDrag(null);
  }

  void reset() {
    _pointer = null;
    _entriesPointer = null;
    _excludedPointer = null;
    _drag = Offset.zero;
    _axis = null;
    _listScrolling = false;
    _overEntries = false;
  }
}
