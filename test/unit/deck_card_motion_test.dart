import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:memoria_flutter/presentation/utils/deck_card_motion.dart';

void main() {
  const Size card = Size(332, 460);
  DeckCardMotion motion(DeckCardRole role, Offset drag) =>
      DeckCardMotion.forCard(role: role, drag: drag, cardSize: card);

  test('v120 center follows both axes and tilts with drag', () {
    expect(motion(DeckCardRole.current, const Offset(105, 0)).offset.dx, 105);
    expect(motion(DeckCardRole.current, const Offset(105, 0)).rotateY, -3);
    expect(motion(DeckCardRole.current, const Offset(0, -185)).offset.dy, -185);
    expect(motion(DeckCardRole.current, const Offset(0, -185)).rotateX, -3);
  });

  test('side cards reproduce v120 approach and retreat', () {
    final DeckCardMotion next = motion(
      DeckCardRole.nextDay,
      const Offset(-210, 0),
    );
    final DeckCardMotion previous = motion(
      DeckCardRole.previousDay,
      const Offset(-210, 0),
    );
    expect(next.offset.dx, 171);
    expect(next.scale, closeTo(.96, .001));
    expect(next.opacity, closeTo(.64, .001));
    expect(next.blur, 2);
    expect(next.rotateY, 6);
    expect(previous.offset.dx, -372);
    expect(previous.opacity, closeTo(.14, .001));
  });

  test(
    'incoming year becomes visible faster and retains responsive spacing',
    () {
      final DeckCardMotion next = motion(
        DeckCardRole.nextYear,
        const Offset(0, -370),
      );
      final DeckCardMotion previous = motion(
        DeckCardRole.previousYear,
        const Offset(0, 370),
      );
      expect(next.offset.dy, 237);
      expect(previous.offset.dy, -237);
      expect(next.opacity, closeTo(.82, .001));
      expect(next.blur, 1);
      expect(next.rotateX, -6);
      expect(previous.rotateX, 6);
    },
  );

  test('incoming date reaches the center fully rendered before selection', () {
    for (final result in [
      motion(DeckCardRole.nextDay, const Offset(-420, 0)),
      motion(DeckCardRole.previousDay, const Offset(420, 0)),
      motion(DeckCardRole.nextYear, const Offset(0, -740)),
      motion(DeckCardRole.previousYear, const Offset(0, 740)),
    ]) {
      expect(result.offset, Offset.zero);
      expect(result.opacity, 1);
      expect(result.scale, 1);
      expect(result.blur, 0);
    }
  });
}
