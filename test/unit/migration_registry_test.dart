import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/data/datasources/local_database.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/migration/legacy_bridge.dart';
import 'package:memoria_flutter/data/migration/legacy_migration_service.dart';
import 'package:memoria_flutter/data/migration/migration_registry.dart';
import 'package:memoria_flutter/data/models/day_record.dart';

class _CountingStep implements MigrationStep {
  _CountingStep(this.status, {this.id = 'step'});

  @override
  final String id;

  @override
  int get version => 1;

  @override
  String get flagKey => 'memoria_migration_${id}_v1';

  final MigrationStatus status;
  int calls = 0;

  @override
  Future<MigrationResult> run() async {
    calls++;
    return MigrationResult(status, migratedDays: 1);
  }
}

void main() {
  test('başarılı adımlar bir kez çalışır', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final _CountingStep step = _CountingStep(MigrationStatus.migrated);
    final MigrationRegistry registry =
        MigrationRegistry(prefs, <MigrationStep>[step]);

    expect(
        (await registry.runPending()).single.status, MigrationStatus.migrated);
    await registry.runPending();

    expect(step.calls, 1);
    expect(await prefs.read(step.flagKey), 'true');
  });

  test('başarısız adım bayrak yazmaz ve tekrar denenir', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final _CountingStep step = _CountingStep(MigrationStatus.failed);
    final MigrationRegistry registry =
        MigrationRegistry(prefs, <MigrationStep>[step]);

    await registry.runPending();
    await registry.runPending();

    expect(step.calls, 2);
    expect(await prefs.read(step.flagKey), isNull);
  });

  test('adımlar tanımlı sırada çalışır', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final _CountingStep first = _CountingStep(
      MigrationStatus.noLegacyData,
      id: 'first',
    );
    final _CountingStep second = _CountingStep(
      MigrationStatus.alreadyDone,
      id: 'second',
    );
    final MigrationRegistry registry = MigrationRegistry(
      prefs,
      <MigrationStep>[first, second],
    );

    final List<MigrationResult> results = await registry.runPending();

    expect(results.length, 2);
    expect(first.calls, 1);
    expect(second.calls, 1);
  });

  test('legacy adım mevcut v120 bayrağını kullanır', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final MigrationRegistry registry = MigrationRegistry(
      prefs,
      <MigrationStep>[
        LegacyMigrationStep(
          LegacyMigrationService(
            bridge: _EmptyBridge(),
            preferences: prefs,
            dayStore: _EmptyDayStore(),
            keyManager: KeyManager(InMemoryKeyStore()),
          ),
        ),
      ],
    );

    final List<MigrationResult> results = await registry.runPending();

    expect(results.single.status, MigrationStatus.noLegacyData);
    expect(results.single.isSuccess, isTrue);
    expect(await prefs.read(AppConstants.prefMigratedV3), 'true');
  });
}

class _EmptyBridge implements LegacyBridge {
  @override
  Future<bool> hasLegacyData() async => false;

  @override
  Future<LegacyPayload> readLegacyPayload() async => const LegacyPayload();
}

class _EmptyDayStore implements DayStore {
  @override
  Future<void> upsertDay(DayRecord record) async {}

  @override
  Future<Map<String, DayRecord>> readAllDays() async => <String, DayRecord>{};

  @override
  Future<void> deleteDay(String dateKey) async {}

  @override
  Future<void> setMeta(String key, String value) async {}

  @override
  Future<String?> getMeta(String key) async => null;
}
