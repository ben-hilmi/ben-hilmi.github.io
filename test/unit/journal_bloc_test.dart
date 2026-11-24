import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/utils/date_utils.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';
import 'package:memoria_flutter/domain/repositories/journal_repository.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_bloc.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_event.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_state.dart';

import '../helpers/in_memory_day_store.dart';

void main() {
  late JournalBloc bloc;
  late JournalRepositoryImpl repository;

  setUp(() {
    repository = JournalRepositoryImpl(
      dayStore: InMemoryDayStore(),
      keyManager: KeyManager(InMemoryKeyStore()),
    );
    bloc = JournalBloc(repository: repository);
  });

  tearDown(() async {
    await bloc.close();
    await repository.close();
  });

  Future<JournalState> waitForMessage(String fragment) =>
      bloc.stream.firstWhere(
        (JournalState state) =>
            state.message != null && state.message!.contains(fragment),
      );

  test('başlangıçta bugünün tarihi seçili', () {
    expect(bloc.state.status, JournalStatus.initial);
    expect(bloc.state.selectedDateKey, JournalDateUtils.todayKey());
  });

  test('JournalStarted veriyi hazır duruma getirir', () async {
    final Future<JournalState> ready = bloc.stream.firstWhere(
      (JournalState state) => state.status == JournalStatus.ready,
    );
    bloc.add(const JournalStarted());
    expect((await ready).status, JournalStatus.ready);
  });

  test('tarih seçimi günün notlarını günceller', () async {
    const String dateKey = '2026-11-18';
    await repository.upsertDay(dateKey, <JournalEntry>[
      const JournalEntry(id: 'a', time: '09:00', text: 'A'),
    ]);

    final Future<JournalState> ready = bloc.stream.firstWhere(
      (JournalState state) => state.status == JournalStatus.ready,
    );
    bloc.add(const JournalStarted());
    await ready;

    final Future<JournalState> updated = bloc.stream.firstWhere(
      (JournalState state) => state.selectedDateKey == dateKey,
    );
    bloc.add(const JournalDateSelected(dateKey));
    final JournalState state = await updated;
    expect(state.selectedEntries.single.text, 'A');
  });

  test('not gönderimi kaydedilir ve state güncellenir', () async {
    const String dateKey = '2026-11-18';
    final Future<JournalState> saved = waitForMessage('kaydedildi');

    bloc.add(
      const JournalEntrySubmitted(
        dateKey,
        JournalEntry(id: 'a', time: '12:00', text: 'Yeni not'),
      ),
    );

    final JournalState state = await saved;
    expect(state.entries[dateKey]!.single.text, 'Yeni not');
  });

  test('geçiken stream olayı doğrudan yazmanın state ini geri almaz', () async {
    const String dateKey = '2026-11-18';
    const JournalEntry savedEntry = JournalEntry(
      id: 'a',
      time: '12:00',
      text: 'Yeni not',
    );
    const JournalEntry staleEntry = JournalEntry(
      id: 'old',
      time: '08:00',
      text: 'Eski not',
    );

    final Future<JournalState> saved = waitForMessage('kaydedildi');
    bloc.add(const JournalEntrySubmitted(dateKey, savedEntry));
    await saved;

    final List<JournalState> emitted = <JournalState>[];
    final StreamSubscription<JournalState> subscription = bloc.stream.listen(
      emitted.add,
    );
    final Future<JournalState> marker = bloc.stream.firstWhere(
      (JournalState state) => state.selectedDateKey == dateKey,
    );

    // Doğrudan yazma revizyonu yükselttikten sonra gelen eski stream olayı.
    bloc.add(
      JournalEntriesReceived(
        <String, List<JournalEntry>>{
          dateKey: <JournalEntry>[staleEntry],
        },
        0,
        0,
      ),
    );
    bloc.add(const JournalDateSelected(dateKey));
    await marker;

    // Yalnızca işaretçi olay emit edilir; bayat olay state'i ezmez.
    expect(emitted, hasLength(1));
    expect(bloc.state.entries[dateKey]!.single, savedEntry);
    await subscription.cancel();
  });

  test('yedek içe aktarma özeti gösterilir', () async {
    final BackupResult backup = await repository.exportBackup();
    final Future<JournalState> imported = waitForMessage('Aktarıldı');

    bloc.add(JournalBackupImported(backup.content));

    expect((await imported).error, isNull);
  });
}
