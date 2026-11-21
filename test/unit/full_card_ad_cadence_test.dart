import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/domain/services/full_card_ad_cadence.dart';

void main() {
  const String day = '2026-11-19';
  const String anchor = '2026-11-19';

  FullCardCadence fresh() => FullCardCadence.fresh(day, anchor);

  test('freshCadence yeni sözleşmeyle başlar', () {
    final FullCardCadence c = fresh();
    expect(c.version, 2);
    expect(c.day, day);
    expect(c.visited, <String>[anchor]);
    expect(c.progress, 0);
    expect(c.hasShown, isFalse);
  });

  test('seedCadence aynı gün yeni tarih ekler, tekrarı saymaz', () {
    final FullCardCadence c = fresh();
    final FullCardCadence seeded = seedCadence(c, day, '2026-11-20');
    expect(seeded.visited, <String>[anchor, '2026-11-20']);
    expect(seeded.progress, 0);
    expect(seedCadence(seeded, day, '2026-11-20'), same(seeded));
    expect(seedCadence(c, '2026-11-20', '2026-11-20').visited, <String>[
      '2026-11-20',
    ]);
  });

  test('visitDay yalnızca yatay ve yeni tarihlerde ilerler', () {
    FullCardCadence c = fresh();
    c = visitDay(
      c,
      day: day,
      from: anchor,
      to: '2026-11-20',
      axis: 'horizontal',
    );
    expect(c.progress, 1);
    expect(
      visitDay(
        c,
        day: day,
        from: '2026-11-20',
        to: '2026-11-21',
        axis: 'vertical',
      ).progress,
      1,
    );
    expect(
      visitDay(
        c,
        day: day,
        from: '2026-11-20',
        to: anchor,
        axis: 'horizontal',
      ).progress,
      1,
    );
  });

  test('cadenceDue ilk reklamda 5, tekrarda 8 gezinme ister', () {
    FullCardCadence c = fresh();
    for (int i = 1; i <= 8; i++) {
      c = visitDay(
        c,
        day: day,
        from: '2026-11-${(19 + i - 1).toString().padLeft(2, '0')}',
        to: '2026-11-${(19 + i).toString().padLeft(2, '0')}',
        axis: 'horizontal',
      );
      expect(cadenceDue(c), i >= 5);
    }
    final FullCardCadence shown = FullCardCadence(
      version: 2,
      day: day,
      visited: c.visited,
      progress: 7,
      hasShown: true,
    );
    expect(cadenceDue(shown), isFalse);
    expect(
      cadenceDue(
        FullCardCadence(
          version: 2,
          day: day,
          visited: c.visited,
          progress: 8,
          hasShown: true,
        ),
      ),
      isTrue,
    );
  });

  test('readCadence bozuk veriyi güvenle sıfırlar', () {
    expect(readCadence('{bozuk', day, anchor).visited, <String>[anchor]);
    expect(readCadence(null, day, anchor).hasShown, isFalse);
    final String wrongDay = jsonEncode(<String, dynamic>{
      'version': 2,
      'day': '2020-01-01',
      'visited': <String>[anchor],
      'progress': 0,
      'hasShown': false,
    });
    expect(readCadence(wrongDay, day, anchor).day, day);
  });

  test('readCadence sürüm 1 ve tekrar eden tarihleri göç eder', () {
    final String v1 = jsonEncode(<String, dynamic>{
      'version': 1,
      'day': day,
      'visited': <String>[anchor, '2026-11-20', '2026-11-20'],
      'progress': 2,
      'hasShown': true,
    });
    final FullCardCadence c = readCadence(v1, day, anchor);
    expect(c.version, 2);
    expect(c.hasShown, isTrue);
    expect(c.visited, <String>[anchor]);
    expect(c.progress, 0);

    final String v2 = jsonEncode(<String, dynamic>{
      'version': 2,
      'day': day,
      'visited': <String>[anchor, '2026-11-20', '2026-11-20'],
      'progress': 1,
      'hasShown': false,
    });
    final FullCardCadence d = readCadence(v2, day, anchor);
    expect(d.visited, <String>[anchor, '2026-11-20']);
  });

  test('aşırı ziyaret listesi reddedilir', () {
    final String tooMany = jsonEncode(<String, dynamic>{
      'version': 2,
      'day': day,
      'visited': List<String>.generate(
        AppConstants.maxVisitedCadenceDates + 1,
        (int i) => '2026-11-${(i % 28 + 1).toString().padLeft(2, '0')}',
      ),
      'progress': 0,
      'hasShown': false,
    });
    expect(readCadence(tooMany, day, anchor).visited, <String>[anchor]);
  });

  test('recordCadencePresentation açılıştan beri ziyaretleri korur', () {
    final FullCardCadence sinceOpen = visitDay(
      fresh(),
      day: day,
      from: anchor,
      to: '2026-11-20',
      axis: 'horizontal',
    );
    final FullCardCadence recorded = recordCadencePresentation(
      fresh(),
      day: day,
      anchor: '2026-11-20',
      sinceOpen: sinceOpen,
    );
    expect(recorded.hasShown, isTrue);
    expect(recorded.progress, 1);
    expect(recorded.visited, contains('2026-11-20'));

    final FullCardCadence stale = recordCadencePresentation(
      fresh(),
      day: day,
      anchor: anchor,
      sinceOpen: FullCardCadence.fresh('2020-01-01', '2020-01-01'),
    );
    expect(stale.visited, <String>[anchor]);
    expect(stale.hasShown, isTrue);
  });
}
