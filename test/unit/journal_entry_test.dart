import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/data/models/journal_entry.dart';

void main() {
  test('toString yalnızca id ve zaman taşır, not içeriğini sızdırmaz', () {
    const JournalEntry entry = JournalEntry(
      id: 'entry-42',
      time: '09:30',
      text: 'Çok gizli günlük metni',
      image: 'data:image/png;base64,AAAA',
      tags: <String>['özel'],
    );

    expect(entry.toString(), 'JournalEntry(entry-42, 09:30)');
    expect(entry.toString(), isNot(contains('gizli')));
    expect(entry.toString(), isNot(contains('base64')));
  });

  test('JSON yuvarlak yolculuğu not içeriğini korur', () {
    const JournalEntry entry = JournalEntry(
      id: '7',
      time: '2026-11-20T09:30',
      text: 'Not',
      favorite: true,
    );

    final JournalEntry decoded = JournalEntry.fromJson(
      entry.toJson(),
      fallbackId: 'fallback',
    );
    expect(decoded, entry);
    expect(decoded.text, 'Not');
  });
}
