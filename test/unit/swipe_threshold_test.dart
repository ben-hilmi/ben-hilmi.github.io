import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/utils/swipe_threshold.dart';

void main() {
  test('55 px üzeri yatay sola kaydırma sonraki gün', () {
    expect(
      SwipeThreshold.resolve(SwipeAxis.horizontal, -60, 4),
      SwipeDirection.next,
    );
    expect(
      SwipeThreshold.resolve(SwipeAxis.horizontal, 70, 2),
      SwipeDirection.previous,
    );
  });

  test('55 px altı kaydırma yok sayılır', () {
    expect(SwipeThreshold.resolve(SwipeAxis.horizontal, -54, 0), isNull);
  });

  test('karşı eksen baskınsa kaydırma yok sayılır', () {
    expect(SwipeThreshold.resolve(SwipeAxis.horizontal, -60, -80), isNull);
    expect(SwipeThreshold.resolve(SwipeAxis.vertical, -80, 60), isNull);
  });

  test('dikey yukarı kaydırma sonraki yıl', () {
    expect(
      SwipeThreshold.resolve(SwipeAxis.vertical, 3, -90),
      SwipeDirection.next,
    );
    expect(
      SwipeThreshold.resolve(SwipeAxis.vertical, 0, 90),
      SwipeDirection.previous,
    );
  });

  test('8 px eşik swipe/scroll ayrımı', () {
    expect(
      SwipeThreshold.isIntentionalSwipe(SwipeAxis.vertical, 1, -12),
      isTrue,
    );
    expect(
      SwipeThreshold.isIntentionalSwipe(SwipeAxis.vertical, 1, -4),
      isFalse,
    );
  });
}
