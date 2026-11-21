import 'package:flutter_test/flutter_test.dart';
import 'package:memoria_flutter/core/crypto/aes_gcm.dart';
import 'package:memoria_flutter/core/crypto/backup_codec.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/data/datasources/local_database.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/migration/legacy_bridge.dart';
import 'package:memoria_flutter/data/migration/legacy_migration_service.dart';
import 'package:memoria_flutter/data/models/day_record.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';

import '../helpers/in_memory_day_store.dart';

class _PhotoDayStore extends InMemoryDayStore implements LargeJournalStore {
  final Map<String, SealedDay> photos = <String, SealedDay>{};
  final Map<String, DayRecord> stagedDays = <String, DayRecord>{};
  bool photoRead = false;

  @override
  Future<bool> hasDays({bool staged = false}) async =>
      (staged ? stagedDays : days).isNotEmpty;

  @override
  Future<bool> hasPhoto(String id) async => photos.containsKey(id);

  @override
  Future<SealedDay?> readPhoto(String id) async {
    photoRead = true;
    return photos[id];
  }

  @override
  Future<void> storePhotos(Map<String, SealedDay> records) async =>
      photos.addAll(records);

  @override
  Future<DayRecord?> readDay(String date, {bool staged = false}) async =>
      (staged ? stagedDays : days)[date];

  @override
  Stream<DayRecord> scanDays() => Stream<DayRecord>.fromIterable(days.values);

  @override
  Stream<DayRecord> scanStagedDays() =>
      Stream<DayRecord>.fromIterable(stagedDays.values);

  @override
  Stream<MapEntry<String, SealedDay>> scanPhotos() =>
      Stream<MapEntry<String, SealedDay>>.fromIterable(photos.entries);

  @override
  Future<void> writeDayWithPhotos(
    DayRecord record,
    Map<String, SealedDay> attachments, {
    bool staged = false,
  }) async {
    photos.addAll(attachments);
    (staged ? stagedDays : days)[record.dateKey] = record;
  }

  @override
  Future<void> commitStagedDays(Map<String, String> metadata) async {
    days.addAll(stagedDays);
    meta.addAll(metadata);
    stagedDays.clear();
  }

  @override
  Future<void> clearStagedDays() async => stagedDays.clear();
}

void main() {
  const String date = '2024-02-29';
  const String photo = 'data:image/png;base64,AAECAwQFBgc=';
  const JournalEntry source = JournalEntry(
    id: 'same-id',
    time: '09:14',
    text: 'Geçmiş not',
    image: photo,
  );

  test('geçişte fotoğraf korunur ve açılışta yüklenmez', () async {
    final _PhotoDayStore store = _PhotoDayStore();
    final InMemoryPreferencesStore preferences = InMemoryPreferencesStore();
    final KeyManager keys = KeyManager(InMemoryKeyStore());
    final LegacyMigrationService migration = LegacyMigrationService(
      bridge: const InMemoryLegacyBridge(LegacyPayload(), hasLegacy: false),
      preferences: preferences,
      dayStore: store,
      keyManager: keys,
    );
    await migration.stageDay(store, date, <JournalEntry>[source]);
    await migration.stageDay(store, date, <JournalEntry>[source]);
    expect(store.days, isEmpty);
    expect(store.photos, hasLength(1));
    expect(await preferences.read(LegacyMigrationService.flagKey), isNull);
    expect(
      (await migration.commitStaged(store, const LegacyPayload())).isSuccess,
      isTrue,
    );
    expect(await preferences.read(LegacyMigrationService.flagKey), 'true');
    final JournalRepositoryImpl repository = JournalRepositoryImpl(
      dayStore: store,
      keyManager: keys,
    );
    addTearDown(repository.close);
    store.photoRead = false;
    final JournalEntry indexed = (await repository.snapshot())[date]!.single;
    expect(indexed.image, startsWith('memoria-photo:'));
    expect(store.photoRead, isFalse);
    expect(
      BackupCodec.decode((await repository.exportBackup()).content)
          .entries[date]!
          .single,
      source,
    );
    final summary = await repository.importBackup(
      BackupCodec.encode(<String, List<JournalEntry>>{
        date: <JournalEntry>[source],
      }),
    );
    expect(summary.duplicates, 1);
    expect((await repository.snapshot())[date], hasLength(1));
  });
}
