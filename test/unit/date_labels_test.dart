import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/utils/date_labels.dart';

void main() {
  const String key = '2026-11-18';

  test('dil bazlı tarih sırası (PRD §11)', () {
    expect(DateLabels.format(key, 'tr'), '18.11.2026');
    expect(DateLabels.format(key, 'de'), '18.11.2026');
    expect(DateLabels.format(key, 'en'), '11/18/2026');
    expect(DateLabels.format(key, 'ja'), '2026.11.18');
    expect(DateLabels.format(key, 'ko'), '2026.11.18');
    expect(DateLabels.format(key, 'zh'), '2026.11.18');
    expect(DateLabels.format(key, 'pt'), '18.11.2026');
  });

  test('ay ve gün adları 7 dilde mevcut', () {
    for (final String lang in <String>[
      'tr',
      'en',
      'de',
      'ja',
      'ko',
      'zh',
      'pt',
    ]) {
      expect(DateLabels.monthName(11, lang), isNotEmpty);
      expect(DateLabels.weekdays[lang]!.length, 7);
    }
    expect(DateLabels.monthName(11, 'tr'), 'Kasım');
    expect(DateLabels.monthName(11, 'en'), 'November');
    expect(DateLabels.monthName(11, 'pt'), 'Novembro');
  });
}
