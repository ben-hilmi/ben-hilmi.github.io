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

  test('ay kısaltmaları 7 dilde ay adlarıyla aynı sıralamadadır', () {
    // Ay sınırı bağlamı (hayalet gün göstergesi, PARITY_CONTRACT §9.1).
    expect(
      DateLabels.monthAbbrevs.keys.toSet(),
      DateLabels.months.keys.toSet(),
    );
    for (final String lang in DateLabels.months.keys) {
      expect(DateLabels.monthAbbrevs[lang]!.length, 12);
    }
    expect(DateLabels.monthAbbrev(11, 'tr'), 'Kas');
    expect(DateLabels.monthAbbrev(11, 'en'), 'Nov');
    expect(DateLabels.monthAbbrev(1, 'en'), 'Jan');
    // CJK'de tam ay adı zaten kısa; kısaltma `months` ile aynıdır.
    expect(DateLabels.monthAbbrev(11, 'ja'), DateLabels.monthName(11, 'ja'));
    // Bilinmeyen dil yedeğe düşer (monthName ile aynı davranış).
    expect(DateLabels.monthAbbrev(11, 'xx'), DateLabels.monthAbbrev(11, 'tr'));
  });
}
