import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/presentation/utils/deck_card_motion.dart';

void main() {
  const int center = 100;

  group('DeckCardMotion', () {
    test('odak kartı tam ölçek, tam opaklık ve ek öteleme yok', () {
      final DeckCardMotion motion = DeckCardMotion.forCard(
        index: center,
        page: center.toDouble(),
        yearDy: 0,
      );

      expect(motion.scale, 1);
      expect(motion.opacity, 1);
      expect(motion.dx, 0);
      expect(motion.dy, 0);
    });

    test('komşu kartlar 14px boşlukla geri plana alınır', () {
      final DeckCardMotion right = DeckCardMotion.forCard(
        index: center + 1,
        page: center.toDouble(),
        yearDy: 0,
      );
      final DeckCardMotion left = DeckCardMotion.forCard(
        index: center - 1,
        page: center.toDouble(),
        yearDy: 0,
      );

      expect(right.dx, DeckCardMotion.neighborGap);
      expect(left.dx, -DeckCardMotion.neighborGap);
      expect(right.scale, closeTo(DeckCardMotion.neighborScale, 0.001));
      expect(left.scale, closeTo(DeckCardMotion.neighborScale, 0.001));
      expect(right.opacity, lessThan(1));
      expect(left.opacity, lessThan(1));
    });

    test('gelecek karta kaydırınca gelen belirginleşir, giden solar', () {
      final DeckCardMotion incoming = DeckCardMotion.forCard(
        index: center + 1,
        page: center + 0.25,
        yearDy: 0,
      );
      final DeckCardMotion outgoing = DeckCardMotion.forCard(
        index: center - 1,
        page: center + 0.25,
        yearDy: 0,
      );
      final DeckCardMotion focused = DeckCardMotion.forCard(
        index: center,
        page: center + 0.25,
        yearDy: 0,
      );

      expect(incoming.opacity, greaterThan(DeckCardMotion.neighborOpacity));
      expect(outgoing.opacity, lessThan(DeckCardMotion.neighborOpacity));
      expect(incoming.dx, lessThan(DeckCardMotion.neighborGap));
      expect(incoming.dx, greaterThan(0));
      // Odak kartı yarı yola kadar parmağını saf PageView ile izler.
      expect(focused.scale, 1);
      expect(focused.opacity, 1);
      expect(focused.dx, 0);
    });

    test('geçen karta kaydırınca yönler tersine döner', () {
      final DeckCardMotion incoming = DeckCardMotion.forCard(
        index: center - 1,
        page: center - 0.25,
        yearDy: 0,
      );
      final DeckCardMotion outgoing = DeckCardMotion.forCard(
        index: center + 1,
        page: center - 0.25,
        yearDy: 0,
      );

      expect(incoming.opacity, greaterThan(DeckCardMotion.neighborOpacity));
      expect(outgoing.opacity, lessThan(DeckCardMotion.neighborOpacity));
      expect(incoming.dx, greaterThan(-DeckCardMotion.neighborGap));
      expect(incoming.dx, lessThan(0));
    });

    test('dikey yıl ötelemesi tüm kartlara eşit uygulanır', () {
      final DeckCardMotion focused = DeckCardMotion.forCard(
        index: center,
        page: center.toDouble(),
        yearDy: -60,
      );
      final DeckCardMotion right = DeckCardMotion.forCard(
        index: center + 1,
        page: center.toDouble(),
        yearDy: -60,
      );
      final DeckCardMotion left = DeckCardMotion.forCard(
        index: center - 1,
        page: center.toDouble(),
        yearDy: -60,
      );

      expect(focused.dy, -60);
      expect(right.dy, -60);
      expect(left.dy, -60);
    });
  });
}
