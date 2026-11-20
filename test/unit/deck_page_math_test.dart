import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/presentation/utils/deck_page_math.dart';

void main() {
  const String today = '2026-11-19';

  group('DeckPageMath', () {
    test('bugünü taban indekse yerleştirir', () {
      expect(DeckPageMath.indexFor(today, todayKey: today), 100000);
      expect(DeckPageMath.keyForIndex(100000, todayKey: today), today);
    });

    test('gün farkını korur', () {
      expect(
        DeckPageMath.indexFor('2026-11-22', todayKey: today),
        100003,
      );
      expect(
        DeckPageMath.indexFor('2026-11-17', todayKey: today),
        99998,
      );
      expect(
        DeckPageMath.keyForIndex(100003, todayKey: today),
        '2026-11-22',
      );
    });

    test('artık yıl ve ay sınırını güvenli geçer', () {
      expect(
        DeckPageMath.keyForIndex(
          DeckPageMath.indexFor('2028-02-28', todayKey: today) + 1,
          todayKey: today,
        ),
        '2028-02-29',
      );
    });
  });
}
