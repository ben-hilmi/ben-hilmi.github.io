import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/utils/date_utils.dart';

void main() {
  test('dateKey her zaman YYYY-MM-DD', () {
    expect(JournalDateUtils.key(DateTime(2026, 11, 18)), '2026-11-18');
    expect(JournalDateUtils.key(DateTime(2026, 1, 5)), '2026-01-05');
    expect(JournalDateUtils.parse('2026-11-18'), DateTime(2026, 11, 18));
  });

  test('yatay gün geçişi', () {
    expect(
      JournalDateUtils.key(
        JournalDateUtils.addDays(DateTime(2026, 3, 1), -1),
      ),
      '2026-02-28',
    );
  });

  test('dikey yıl geçişi artık yılı korur', () {
    expect(
      JournalDateUtils.key(
        JournalDateUtils.addYears(DateTime(2024, 2, 29), 1),
      ),
      '2025-02-28',
    );
    expect(
      JournalDateUtils.key(
        JournalDateUtils.addYears(DateTime(2024, 2, 29), 4),
      ),
      '2028-02-29',
    );
  });
}
