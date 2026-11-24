import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/crypto_constants.dart';
import 'package:memoria_flutter/core/crypto/backup_codec.dart';
import 'package:memoria_flutter/core/crypto/day_key_missing_exception.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/data/models/backup_model.dart';
import 'package:memoria_flutter/data/models/day_record.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';
import 'package:memoria_flutter/domain/repositories/journal_repository.dart';
import 'package:memoria_flutter/domain/usecases/journal_usecases.dart';

import '../helpers/in_memory_day_store.dart';

class _GatedDayStore extends InMemoryDayStore {
  final Completer<void> gate = Completer<void>();
  int readCalls = 0;

  @override
  Future<Map<String, DayRecord>> readAllDays() async {
    readCalls++;
    await gate.future;
    return super.readAllDays();
  }
}

JournalRepositoryImpl _repository(
  InMemoryDayStore store, {
  KeyManager? keyManager,
}) => JournalRepositoryImpl(
  dayStore: store,
  keyManager: keyManager ?? KeyManager(InMemoryKeyStore()),
);

void main() {
  test('taslaklar şifreli kalır ve kaydedilen taslak geri gelmez', () async {
    final InMemoryDayStore store = InMemoryDayStore();
    final KeyManager keys = KeyManager(InMemoryKeyStore());
    final JournalRepositoryImpl first = _repository(store, keyManager: keys);
    const String oldDay = '2026-11-19';
    const String recentDay = '2026-11-20';
    const String draftText = 'Yayımlanmamış günlük metni';
    await first.storeDraft(oldDay, const DraftModel(text: 'Eski taslak'));
    await first.storeDraft(
      recentDay,
      const DraftModel(text: draftText, entryId: 'composer-id'),
    );
    await first.clearDraft(recentDay, entryId: 'another-composer');
    expect(store.meta[CryptoConstants.extrasAad], isNot(contains(draftText)));
    await first.close();

    final JournalRepositoryImpl second = _repository(store, keyManager: keys);
    final JournalDraft? recent = await second.latestDraft();
    expect(recent?.dateKey, recentDay);
    expect(recent?.draft.text, draftText);
    expect(recent?.draft.entryId, 'composer-id');
    await SaveEntry(second)(
      recentDay,
      const JournalEntry(id: 'composer-id', time: '12:00', text: draftText),
    );
    await second.close();

    final JournalRepositoryImpl third = _repository(store, keyManager: keys);
    expect((await third.latestDraft())?.dateKey, oldDay);
    await third.clearDraft(oldDay, entryId: null);
    expect(await third.latestDraft(), isNull);
    await third.close();
  });

  test('eşzamanlı eklemeler aynı günde iki notu da korur', () async {
    final InMemoryDayStore store = InMemoryDayStore();
    final JournalRepositoryImpl repository = _repository(store);
    final SaveEntry save = SaveEntry(repository);
    await Future.wait(<Future<void>>[
      save(
        '2026-11-21',
        const JournalEntry(id: 'a', time: '12:00', text: 'ilk'),
      ),
      save(
        '2026-11-21',
        const JournalEntry(id: 'b', time: '12:01', text: 'ikinci'),
      ),
    ]);
    expect(
      (await repository.snapshot())['2026-11-21']!.map((e) => e.id),
      <String>['a', 'b'],
    );
    await repository.close();
  });

  test('ekleme ve silme aynı yazma kuyruğunda birbirini ezmez', () async {
    final JournalRepositoryImpl repository = _repository(InMemoryDayStore());
    final SaveEntry save = SaveEntry(repository);
    await save(
      '2026-11-21',
      const JournalEntry(id: 'a', time: '12:00', text: 'ilk'),
    );
    await Future.wait(<Future<void>>[
      save(
        '2026-11-21',
        const JournalEntry(id: 'b', time: '12:01', text: 'ikinci'),
      ),
      repository.deleteEntry('2026-11-21', 'a'),
    ]);
    expect((await repository.snapshot())['2026-11-21']!.single.id, 'b');
    await repository.close();
  });
  const String dateKey = '2026-11-18';
  const JournalEntry entry = JournalEntry(
    id: 'a',
    time: '09:00',
    text: 'sır içeren not',
  );

  test(
    'taslak/çöp extras düz metin saklanmaz ve şifreli geri okunur',
    () async {
      final InMemoryDayStore store = InMemoryDayStore();
      final InMemoryKeyStore keyStore = InMemoryKeyStore();
      final KeyManager keyManager = KeyManager(keyStore);
      final JournalRepositoryImpl repository = _repository(
        store,
        keyManager: keyManager,
      );

      await repository.importBackup(
        BackupCodec.encode(
          <String, List<JournalEntry>>{},
          drafts: <String, DraftModel>{
            dateKey: const DraftModel(text: 'gizli taslak metni'),
          },
          trash: <TrashItem>[
            const TrashItem(
              trashId: 't1',
              dateKey: dateKey,
              entry: JournalEntry(id: 'e1', time: '09:00', text: 'gizli çöp'),
              deletedAt: '2026-11-18T00:00:00.000Z',
            ),
          ],
        ),
      );

      final String? raw = store.meta['journal_extras_v1'];
      expect(raw, isNotNull);
      expect(raw, isNot(contains('gizli taslak metni')));
      expect(raw, isNot(contains('gizli çöp')));
      final Map<String, dynamic> envelope =
          jsonDecode(raw!) as Map<String, dynamic>;
      expect(envelope['version'], CryptoConstants.extrasEnvelopeVersion);
      expect(envelope['sealed'], isA<Map>());

      final JournalRepositoryImpl reloaded = _repository(
        store,
        keyManager: KeyManager(keyStore),
      );
      final BackupResult backup = await reloaded.exportBackup();
      final BackupModel decoded = BackupCodec.decode(backup.content);
      expect(decoded.drafts[dateKey]!.text, 'gizli taslak metni');
      expect(decoded.trash.single.entry.text, 'gizli çöp');

      await repository.close();
      await reloaded.close();
    },
  );

  test('v1 düz metin extras okunur ve sonraki yazmada şifrelenir', () async {
    final InMemoryDayStore store = InMemoryDayStore();
    store.meta['journal_extras_v1'] = jsonEncode(<String, dynamic>{
      'drafts': <String, dynamic>{
        dateKey: <String, dynamic>{'text': 'eski taslak'},
      },
      'trash': <dynamic>[],
    });
    final JournalRepositoryImpl repository = _repository(store);

    final BackupResult backup = await repository.exportBackup();
    expect(
      BackupCodec.decode(backup.content).drafts[dateKey]!.text,
      'eski taslak',
    );

    await repository.importBackup(
      BackupCodec.encode(<String, List<JournalEntry>>{}),
    );
    final String? raw = store.meta['journal_extras_v1'];
    expect(raw, isNotNull);
    expect(raw, isNot(contains('eski taslak')));
    expect(jsonDecode(raw!)['version'], CryptoConstants.extrasEnvelopeVersion);
    await repository.close();
  });

  test('şifreli gün varken anahtar yoksa yeni anahtar üretilmez', () async {
    final InMemoryDayStore store = InMemoryDayStore();
    final InMemoryKeyStore keyStore = InMemoryKeyStore();
    final KeyManager keyManager = KeyManager(keyStore);
    final JournalRepositoryImpl seed = _repository(
      store,
      keyManager: keyManager,
    );
    await seed.upsertDay(dateKey, <JournalEntry>[entry]);

    final List<int> originalKey = (await keyManager.readValidDayKey())!;
    await keyStore.delete(keyManager.keyName);

    Future<void> expectMissingKey(Future<Object?> Function() action) async {
      try {
        await action();
        fail('DayKeyMissingException bekleniyordu');
      } on DayKeyMissingException {
        // Beklenen davranış.
      }
    }

    final JournalRepositoryImpl repository = _repository(
      store,
      keyManager: keyManager,
    );
    await expectMissingKey(() => repository.snapshot());
    expect(await keyStore.read(keyManager.keyName), isNull);
    await expectMissingKey(() => repository.watchAll().first);

    // Hata sonrası memo temizlenir; anahtar geri gelince retry çalışır.
    await keyStore.write(keyManager.keyName, originalKey);
    expect((await repository.snapshot())[dateKey]!.single, entry);

    await seed.close();
    await repository.close();
  });

  test(
    'yükleme beklerken yapılan yazma cache i eski veriyle ezilmez',
    () async {
      final _GatedDayStore store = _GatedDayStore();
      final JournalRepositoryImpl repository = _repository(store);

      final Future<void> write = repository.upsertDay(dateKey, <JournalEntry>[
        entry,
      ]);
      final Future<JournalEntries> snapshot = repository.snapshot();

      // Anahtar okuması da async; yükleme başlayana kadar bir mikrogörev beklenir.
      await Future<void>.delayed(Duration.zero);
      // Aynı yükleme future'ı paylaşılır; ikinci bir okuma yapılmaz.
      expect(store.readCalls, 1);
      store.gate.complete();

      // Eşzamanlı snapshot eski anlık görüntüyü görebilir; önemli olan yükleme
      // future'ının paylaşılması ve yazmanın load tarafından ezilmemesidir.
      await snapshot;
      await write;
      final JournalEntries entries = await repository.snapshot();
      expect(entries[dateKey]!.single, entry);
      expect(store.readCalls, 1);
      await repository.close();
    },
  );

  test('reload aktif yüklemeyi bekler, eşzamanlı ikinci yükleme açılmaz', () async {
    final _GatedDayStore store = _GatedDayStore();
    final JournalRepositoryImpl repository = _repository(store);

    final Future<JournalEntries> first = repository.snapshot();
    final Future<void> reload = repository.reload();
    final Future<JournalEntries> afterReload = repository.snapshot();

    // Anahtar okuması da async; ilk yükleme gate'te beklerken reload onu bekler.
    await Future<void>.delayed(Duration.zero);
    expect(store.readCalls, 1);

    store.gate.complete();
    await first;
    await reload;
    final JournalEntries entries = await afterReload;

    // reload tam bir yeniden okuma yapar; üçüncü çağrı yeni yükleme başlatmaz.
    expect(store.readCalls, 2);
    expect(entries, isEmpty);
    await repository.close();
  });

  test('bozuk şifreli extras günleri düşürmez', () async {
    final InMemoryDayStore store = InMemoryDayStore();
    final InMemoryKeyStore keyStore = InMemoryKeyStore();
    final KeyManager keyManager = KeyManager(keyStore);
    final JournalRepositoryImpl seed = _repository(
      store,
      keyManager: keyManager,
    );
    await seed.upsertDay(dateKey, <JournalEntry>[entry]);
    store.meta['journal_extras_v1'] = jsonEncode(<String, dynamic>{
      'version': CryptoConstants.extrasEnvelopeVersion,
      'sealed': <String, dynamic>{
        'version': CryptoConstants.dayVersion,
        'provider': 'android',
        'iv': 'AAAA',
        'data': 'AAAA',
      },
    });

    final JournalRepositoryImpl repository = _repository(
      store,
      keyManager: keyManager,
    );
    expect((await repository.snapshot())[dateKey]!.single, entry);
    await seed.close();
    await repository.close();
  });

  test('anahtar varken bozuk gün atlanır, diğer günler okunur', () async {
    final InMemoryDayStore store = InMemoryDayStore();
    final InMemoryKeyStore keyStore = InMemoryKeyStore();
    final KeyManager keyManager = KeyManager(keyStore);
    final JournalRepositoryImpl seed = _repository(
      store,
      keyManager: keyManager,
    );
    await seed.upsertDay(dateKey, <JournalEntry>[entry]);
    store.days['2026-11-17'] = const DayRecord(
      dateKey: '2026-11-17',
      version: 2,
      provider: 'web',
      iv: 'AAAA',
      data: 'AAAA',
    );

    final JournalRepositoryImpl repository = _repository(
      store,
      keyManager: keyManager,
    );
    final JournalEntries snapshot = await repository.snapshot();

    expect(snapshot.containsKey('2026-11-17'), isFalse);
    expect(snapshot[dateKey]!.single, entry);
    expect(store.days.containsKey('2026-11-17'), isTrue);
    final DayRecord original = store.days['2026-11-17']!;
    await expectLater(
      repository.upsertDay('2026-11-17', <JournalEntry>[entry]),
      throwsA(isA<BackupException>()),
    );
    await expectLater(
      repository.deleteEntry('2026-11-17', 'a'),
      throwsA(isA<BackupException>()),
    );
    await expectLater(
      repository.exportBackup(),
      throwsA(isA<BackupException>()),
    );
    await expectLater(
      repository.importBackup(
        BackupCodec.encode(<String, List<JournalEntry>>{
          '2026-11-17': <JournalEntry>[entry],
        }),
      ),
      throwsA(isA<BackupException>()),
    );
    expect(store.days['2026-11-17'], same(original));
    // An error on a protected day does not poison subsequent good writes.
    await repository.saveEntry('2026-11-19', entry);
    expect((await repository.snapshot())['2026-11-19']!.single.id, entry.id);
    await seed.close();
    await repository.close();
  });
}
