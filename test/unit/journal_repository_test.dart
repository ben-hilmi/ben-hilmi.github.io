import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/data/models/day_record.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';
import 'package:memoria_flutter/domain/repositories/journal_repository.dart';

import '../helpers/in_memory_day_store.dart';

JournalRepositoryImpl _repository(InMemoryDayStore store) =>
    JournalRepositoryImpl(
      dayStore: store,
      keyManager: KeyManager(InMemoryKeyStore()),
    );

void main() {
  const String dateKey = '2026-11-18';

  test('not kaydedilir, şifreli yazılır ve geri okunur', () async {
    final InMemoryDayStore store = InMemoryDayStore();
    final JournalRepositoryImpl repository = _repository(store);
    const JournalEntry entry = JournalEntry(
      id: 'a',
      time: '14:30',
      text: 'İlk not',
      color: 'purple',
    );

    await repository.upsertDay(dateKey, <JournalEntry>[entry]);
    final JournalEntries snapshot = await repository.snapshot();

    expect(snapshot[dateKey]!.single, entry);
    expect(store.days, hasLength(1));
    expect(store.days[dateKey]!.version, 2);
    expect(store.days[dateKey]!.provider, 'android');
    await repository.close();
  });

  test('boş gün kaydı silinir', () async {
    final InMemoryDayStore store = InMemoryDayStore();
    final JournalRepositoryImpl repository = _repository(store);
    await repository.upsertDay(
      dateKey,
      <JournalEntry>[
        const JournalEntry(id: 'a', time: '10:00', text: 'x'),
      ],
    );
    await repository.upsertDay(dateKey, <JournalEntry>[]);

    expect(store.days, isEmpty);
    expect((await repository.snapshot())[dateKey], isNull);
    await repository.close();
  });

  test('tek not silinir, diğerleri korunur', () async {
    final InMemoryDayStore store = InMemoryDayStore();
    final JournalRepositoryImpl repository = _repository(store);
    await repository.upsertDay(dateKey, <JournalEntry>[
      const JournalEntry(id: 'a', time: '10:00', text: 'A'),
      const JournalEntry(id: 'b', time: '11:00', text: 'B'),
    ]);

    await repository.deleteEntry(dateKey, 'a');

    expect(
      (await repository.snapshot())[dateKey]!.map((JournalEntry e) => e.id),
      <String>['b'],
    );
    await repository.close();
  });

  test('watchAll ilk anlık görüntüyü verir', () async {
    final InMemoryDayStore store = InMemoryDayStore();
    final JournalRepositoryImpl repository = _repository(store);
    await repository.upsertDay(
      dateKey,
      <JournalEntry>[
        const JournalEntry(id: 'a', time: '09:00', text: 'A'),
      ],
    );

    final JournalEntries first = await repository.watchAll().first;
    expect(first[dateKey]!.single.text, 'A');
    await repository.close();
  });

  test('yedek dışa/içe aktarma turu veriyi korur', () async {
    final InMemoryDayStore firstStore = InMemoryDayStore();
    final JournalRepositoryImpl first = _repository(firstStore);
    await first.upsertDay(dateKey, <JournalEntry>[
      const JournalEntry(id: 'a', time: '09:00', text: 'Aktarılacak'),
    ]);
    final BackupResult backup = await first.exportBackup();

    final JournalRepositoryImpl second = _repository(InMemoryDayStore());
    final ImportSummary summary = await second.importBackup(backup.content);

    expect(summary.days, 1);
    expect(summary.added, 1);
    expect((await second.snapshot())[dateKey]!.single.text, 'Aktarılacak');
    await first.close();
    await second.close();
  });

  test('aynı yedeğin tekrar içe aktarılması duplicate sayılır', () async {
    final JournalRepositoryImpl repository = _repository(InMemoryDayStore());
    await repository.upsertDay(dateKey, <JournalEntry>[
      const JournalEntry(id: 'a', time: '09:00', text: 'A'),
    ]);
    final BackupResult backup = await repository.exportBackup();

    final ImportSummary summary = await repository.importBackup(backup.content);
    expect(summary.duplicates, 1);
    expect(summary.added, 0);
    expect((await repository.snapshot())[dateKey], hasLength(1));
    await repository.close();
  });

  test('bozuk şifreli gün atlanır, diğer günler okunur', () async {
    final InMemoryDayStore store = InMemoryDayStore();
    store.days['2026-11-17'] = const DayRecord(
      dateKey: '2026-11-17',
      version: 2,
      provider: 'web',
      iv: 'AAAA',
      data: 'AAAA',
    );
    // Fail-closed C2: bozuk gün satırı varsa anahtar önceden mevcut olmalı.
    final KeyManager keyManager = KeyManager(InMemoryKeyStore());
    await keyManager.getOrCreateDayKey();
    final JournalRepositoryImpl repository = JournalRepositoryImpl(
      dayStore: store,
      keyManager: keyManager,
    );
    await repository.upsertDay(
      dateKey,
      <JournalEntry>[
        const JournalEntry(id: 'a', time: '09:00', text: 'Sağlam'),
      ],
    );

    final JournalEntries snapshot = await repository.snapshot();
    expect(snapshot.containsKey('2026-11-17'), isFalse);
    expect(snapshot[dateKey]!.single.text, 'Sağlam');
    expect(store.days.containsKey('2026-11-17'), isTrue);
    await repository.close();
  });
}
