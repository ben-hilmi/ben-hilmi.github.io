import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/utils/swipe_threshold.dart';
import 'package:memoria_flutter/presentation/utils/deck_gesture_tracker.dart';

class _Harness {
  bool armed = false;
  bool hintVisible = false;
  int interactions = 0;
  int hintDismissals = 0;
  bool? fullCardNext;
  SwipeDirection? verticalSwipe;
  final List<double?> verticalDrags = <double?>[];

  late final DeckGestureTracker tracker = DeckGestureTracker(
    isFullCardArmed: () => armed,
    isDayHintVisible: () => hintVisible,
    onUserInteraction: () => interactions++,
    onFullCardIntercept: ({required bool next}) => fullCardNext = next,
    onDismissDayHint: () => hintDismissals++,
    onVerticalSwipe: (SwipeDirection direction) => verticalSwipe = direction,
    onVerticalDrag: (double? dy) => verticalDrags.add(dy),
  );

  void down([Offset position = const Offset(200, 300)]) =>
      tracker.down(PointerDownEvent(pointer: 1, position: position));

  void move(Offset position) =>
      tracker.move(PointerMoveEvent(pointer: 1, position: position));

  void up([Offset position = const Offset(200, 300)]) =>
      tracker.up(PointerUpEvent(pointer: 1, position: position));

  void noteScroll({
    required double dy,
    double extentBefore = 0,
    double extentAfter = 0,
  }) {
    tracker.markVerticalScrollInProgress(
      dy: dy,
      extentBefore: extentBefore,
      extentAfter: extentAfter,
    );
  }
}

void main() {
  group('DeckGestureTracker', () {
    test(
      'nudge yalnızca gesture sonunda kapanır, kaydırma sırasında durur',
      () {
        final _Harness h = _Harness()
          ..down()
          ..move(const Offset(202, 240));
        expect(h.interactions, 0);
        h.up(const Offset(202, 240));
        expect(h.interactions, 1);

        final _Harness cancelled = _Harness()..down();
        cancelled.tracker.cancel(
          const PointerCancelEvent(pointer: 1, position: Offset(200, 300)),
        );
        expect(cancelled.interactions, 1);
      },
    );

    test('tam kart hazırsa yatay kaydırma PageView yerine reklama gider', () {
      final _Harness h = _Harness()
        ..armed = true
        ..down()
        ..move(const Offset(120, 305));

      expect(h.fullCardNext, true);
      h.up(const Offset(120, 305));
      expect(h.verticalSwipe, isNull);
    });

    test('sağa kaydırma geçmiş günü hedefler', () {
      final _Harness h = _Harness()
        ..armed = true
        ..down()
        ..move(const Offset(280, 305));

      expect(h.fullCardNext, false);
    });

    test('reklam kapalıyken intercept yapılmaz', () {
      final _Harness h = _Harness()..down();
      h.move(const Offset(120, 305));
      expect(h.fullCardNext, isNull);
    });

    test('yatay ipucu hareketi ipucunu kapatır, dikey hareket kapatmaz', () {
      final _Harness h = _Harness()
        ..hintVisible = true
        ..down()
        ..move(const Offset(216, 302));
      expect(h.hintDismissals, 1);

      final _Harness vertical = _Harness()
        ..hintVisible = true
        ..down()
        ..move(const Offset(202, 320));
      expect(vertical.hintDismissals, 0);
    });

    test('dikey baskın kaydırma yılı değiştirir', () {
      final _Harness next = _Harness()
        ..down()
        ..move(const Offset(202, 240))
        ..up(const Offset(202, 240));
      expect(next.verticalSwipe, SwipeDirection.next);

      final _Harness previous = _Harness()
        ..down()
        ..move(const Offset(202, 370))
        ..up(const Offset(202, 370));
      expect(previous.verticalSwipe, SwipeDirection.previous);
    });

    test('yatay sayfa kaydırması yılı değiştirmez', () {
      final _Harness h = _Harness()
        ..down()
        ..move(const Offset(120, 302))
        ..up(const Offset(120, 302));
      expect(h.verticalSwipe, isNull);
    });

    test('kaydırılabilir not listesi yılı değiştirmez', () {
      final _Harness h = _Harness()
        ..down()
        ..move(const Offset(202, 240));
      h.noteScroll(dy: -60, extentAfter: 320);
      h.up(const Offset(202, 240));
      expect(h.verticalSwipe, isNull);
    });

    test('liste sınırına gelince dikey yıl kaydırması kilitten çıkar', () {
      final _Harness h = _Harness()
        ..down()
        ..move(const Offset(202, 240));
      h.noteScroll(dy: -60, extentAfter: 320);
      expect(h.verticalDrags, contains(null));
      expect(h.verticalSwipe, isNull);

      h.noteScroll(dy: -60, extentAfter: 0);
      h.move(const Offset(202, 200));
      h.up(const Offset(202, 200));

      expect(h.verticalDrags.last, isNotNull);
      expect(h.verticalSwipe, SwipeDirection.next);
    });

    test('içeriği sığan not listesi dikey yıl kaydırmasını engellemez', () {
      final _Harness h = _Harness()
        ..down()
        ..move(const Offset(202, 240));
      h.noteScroll(dy: -60);
      h.up(const Offset(202, 240));
      expect(h.verticalSwipe, SwipeDirection.next);
    });

    test('not listesi alt sınırdayken yukarı kaydırma yılı değiştirir', () {
      final _Harness h = _Harness()
        ..down()
        ..move(const Offset(202, 240));
      h.noteScroll(dy: -60, extentBefore: 320, extentAfter: 0);
      h.up(const Offset(202, 240));
      expect(h.verticalSwipe, SwipeDirection.next);
    });

    test('not listesi üst sınırdayken aşağı kaydırma yılı değiştirir', () {
      final _Harness h = _Harness()
        ..down()
        ..move(const Offset(202, 370));
      h.noteScroll(dy: 70, extentBefore: 0, extentAfter: 320);
      h.up(const Offset(202, 370));
      expect(h.verticalSwipe, SwipeDirection.previous);
    });

    test('tam kart hazırken dikey kaydırma reklamı tetiklemez', () {
      final _Harness h = _Harness()
        ..armed = true
        ..down()
        ..move(const Offset(202, 240))
        ..up(const Offset(202, 240));
      expect(h.fullCardNext, isNull);
      expect(h.verticalSwipe, SwipeDirection.next);
    });

    test('cancel pointer durumunu temizler', () {
      final _Harness h = _Harness()
        ..armed = true
        ..down();
      h.tracker.cancel(
        const PointerCancelEvent(pointer: 1, position: Offset(200, 300)),
      );
      h.move(const Offset(120, 305));
      expect(h.fullCardNext, isNull);
    });
  });
}
