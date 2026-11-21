import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memoria_flutter/core/utils/swipe_threshold.dart';
import 'package:memoria_flutter/presentation/utils/deck_gesture_tracker.dart';

class _Harness {
  final List<Offset?> drags = [];
  (SwipeAxis, SwipeDirection)? navigation;
  int hintDismissals = 0;
  int interactions = 0;
  bool scrollEntries = false;

  late final DeckGestureTracker tracker = DeckGestureTracker(
    canScrollEntries: (_) => scrollEntries,
    onUserInteraction: () => interactions++,
    onDrag: drags.add,
    onSwipe: (axis, direction) => navigation = (axis, direction),
    onHorizontalDrag: () => hintDismissals++,
  );

  void down() => tracker.down(
    const PointerDownEvent(pointer: 1, position: Offset(100, 100)),
  );
  void move(Offset delta) => tracker.move(
    PointerMoveEvent(pointer: 1, position: const Offset(100, 100) + delta),
  );
  void up() => tracker.up(const PointerUpEvent(pointer: 1));
}

void main() {
  test('both directions on each axis track exactly and commit on release', () {
    for (final (drag, axis, direction) in [
      (const Offset(-60, 0), SwipeAxis.horizontal, SwipeDirection.next),
      (const Offset(60, 0), SwipeAxis.horizontal, SwipeDirection.previous),
      (const Offset(0, -60), SwipeAxis.vertical, SwipeDirection.next),
      (const Offset(0, 60), SwipeAxis.vertical, SwipeDirection.previous),
    ]) {
      final h = _Harness()
        ..down()
        ..move(drag);
      expect(h.drags, [drag]);
      expect(h.navigation, isNull);
      h.up();
      expect(h.navigation, (axis, direction));
      expect(h.interactions, 1);
    }
  });

  test('diagonal movement waits for a clear direction then locks the axis', () {
    final h = _Harness()
      ..down()
      ..move(const Offset(20, -19));
    expect(h.drags, isEmpty);
    h.move(const Offset(4, -28));
    h.move(const Offset(90, -66));
    expect(h.drags, [const Offset(0, -28), const Offset(0, -66)]);
    expect(h.hintDismissals, 0);
    h.up();
    expect(h.navigation, (SwipeAxis.vertical, SwipeDirection.next));
  });

  test('55 px and cancellation restore the card without changing the date', () {
    final h = _Harness()
      ..down()
      ..move(const Offset(-55, 0))
      ..up();
    expect(h.drags, [const Offset(-55, 0), null]);
    expect(h.navigation, isNull);
    h.down();
    h.move(const Offset(0, 160));
    h.tracker.cancel(const PointerCancelEvent(pointer: 1));
    expect(h.drags.last, isNull);
    expect(h.navigation, isNull);
  });

  test('scrollable notes consume vertical movement for the entire gesture', () {
    final h = _Harness()..scrollEntries = true;
    h.tracker.startOnEntries(1);
    h.down();
    h.move(const Offset(0, -60));
    h.scrollEntries = false;
    h.move(const Offset(0, -130));
    h.up();
    expect(h.drags, isEmpty);
    expect(h.navigation, isNull);
  });

  test('notes at their scroll boundary allow a year swipe', () {
    final h = _Harness();
    h.tracker.startOnEntries(1);
    h.down();
    h.move(const Offset(0, 84));
    h.up();
    expect(h.navigation, (SwipeAxis.vertical, SwipeDirection.previous));
  });

  test('a gesture from a control cannot navigate', () {
    final h = _Harness();
    h.tracker.excludePointer(1);
    h.down();
    h.move(const Offset(-120, 0));
    h.up();
    expect(h.drags, isEmpty);
    expect(h.navigation, isNull);
  });
}
