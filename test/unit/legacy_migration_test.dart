import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/crypto_constants.dart';
import 'package:memoria_flutter/core/crypto/aes_gcm.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/crypto/legacy_xor.dart';
import 'package:memoria_flutter/data/datasources/local_database.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/migration/legacy_bridge.dart';
import 'package:memoria_flutter/data/migration/legacy_migration_service.dart';
import 'package:memoria_flutter/data/migration/legacy_web_export.dart';
import 'package:memoria_flutter/data/models/day_record.dart';

class FakeBridge implements LegacyBridge {
  FakeBridge({this.hasLegacy = true, this.payload});

  bool hasLegacy;
  LegacyPayload? payload;
  int readCount = 0;

  @override
  Future<bool> hasLegacyData() async => hasLegacy;

  @override
  Future<LegacyPayload> readLegacyPayload() async {
    readCount++;
    return payload ?? const LegacyPayload();
  }
}

class FakeDayStore implements DayStore {
  final List<DayRecord> records = <DayRecord>[];

  @override
  Future<void> upsertDay(DayRecord record) async => records.add(record);

  @override
  Future<Map<String, DayRecord>> readAllDays() async => <String, DayRecord>{
    for (final DayRecord record in records) record.dateKey: record,
  };

  @override
  Future<void> deleteDay(String dateKey) async =>
      records.removeWhere((DayRecord record) => record.dateKey == dateKey);

  @override
  Future<void> setMeta(String key, String value) async {}

  @override
  Future<String?> getMeta(String key) async => null;
}

class FakeKeystoreDecryptor implements LegacyKeystoreDecryptor {
  FakeKeystoreDecryptor({
    this.nativeHasLegacy = false,
    this.plain = '[]',
    this.shouldFail = false,
  });

  bool nativeHasLegacy;
  String plain;
  bool shouldFail;
  final List<String> calls = <String>[];

  @override
  Future<bool> hasLegacyWebViewData() async => nativeHasLegacy;

  @override
  Future<String> decrypt({
    required String dateKey,
    required String iv,
    required String data,
  }) async {
    calls.add(dateKey);
    if (shouldFail) throw Exception('keystore alias missing');
    return plain;
  }
}

void main() {
  late InMemoryPreferencesStore preferences;
  late InMemorySecureKeyValueStore secureStore;
  late FakeDayStore dayStore;
  late KeyManager keyManager;
  final List<int> oldKey = List<int>.generate(32, (int i) => i);

  setUp(() {
    preferences = InMemoryPreferencesStore();
    secureStore = InMemorySecureKeyValueStore();
    dayStore = FakeDayStore();
    keyManager = KeyManager(InMemoryKeyStore());
  });

  LegacyMigrationService serviceFor(
    LegacyBridge bridge, {
    bool withSecureStore = true,
  }) => LegacyMigrationService(
    bridge: bridge,
    preferences: preferences,
    dayStore: dayStore,
    keyManager: keyManager,
    secureStore: withSecureStore ? secureStore : null,
  );

  group('Faz 1.5 — güvenli migrasyon', () {
    test('JSON yedek migrasyonu SQLite kaydına yazılıyor', () async {
      const LegacyPayload payload = LegacyPayload(
        backupJson: '{"2026-11-18":[{"id":"x","time":"12:00","text":"Not"}]}',
        pinHash: _storedPin,
      );
      final MigrationResult result = await serviceFor(
        FakeBridge(payload: payload),
      ).run();

      expect(result.status, MigrationStatus.migrated);
      expect(result.migratedDays, 1);
      expect(dayStore.records, hasLength(1));
      expect(await preferences.read(LegacyMigrationService.flagKey), 'true');
      // PIN hash güvenli depoya yazılır, SharedPreferences'da kalmaz.
      expect(
        await secureStore.read(CryptoConstants.pinHashStorageKey),
        _storedPin,
      );
      expect(
        await preferences.read(LegacyMigrationService.legacyPinKey),
        isNull,
      );
      expect(await preferences.read(CryptoConstants.pinHashStorageKey), isNull);

      final List<int>? newKey = await keyManager.readDayKey();
      final String plain = await DayCipher().open(
        dateKey: '2026-11-18',
        sealed: dayStore.records.single.sealed,
        key: newKey!,
      );
      expect((jsonDecode(plain) as List<dynamic>).first['text'], 'Not');
    });

    test('eski veri yoksa bayrak yazılır ve normal açılış yapılır', () async {
      final MigrationResult result = await serviceFor(
        FakeBridge(hasLegacy: false),
      ).run();

      expect(result.status, MigrationStatus.noLegacyData);
      expect(await preferences.read(LegacyMigrationService.flagKey), 'true');
      expect(dayStore.records, isEmpty);
    });

    test('ikinci açılışta migrasyon tekrar çalışmaz', () async {
      await preferences.write(LegacyMigrationService.flagKey, 'true');
      final FakeBridge bridge = FakeBridge();
      final MigrationResult result = await serviceFor(bridge).run();

      expect(result.status, MigrationStatus.alreadyDone);
      expect(bridge.readCount, 0);
    });

    test('köprü okuyamıyorsa veri silinmez, yedek yolu önerilir', () async {
      const LegacyPayload payload = LegacyPayload(
        diagnostics: UnavailableLegacyBridge.reason,
      );
      final MigrationResult result = await serviceFor(
        FakeBridge(payload: payload),
      ).run();

      expect(result.status, MigrationStatus.needsManualBackup);
      expect(result.message, UnavailableLegacyBridge.reason);
      expect(await preferences.read(LegacyMigrationService.flagKey), isNull);
      expect(dayStore.records, isEmpty);
    });

    test('şifreli günler AAD=dateKey ile çözülüp aktarılıyor', () async {
      const String dateKey = '2026-11-18';
      const String plain = '[{"id":"a","time":"12:00","text":"Şifreli not"}]';
      final SealedDay sealed = await DayCipher().seal(
        dateKey: dateKey,
        plainText: plain,
        key: oldKey,
      );
      final LegacyPayload payload = LegacyPayload(
        sealedDays: <String, String>{dateKey: jsonEncode(sealed.toJson())},
        dayKey: oldKey,
      );

      final MigrationResult result = await serviceFor(
        FakeBridge(payload: payload),
      ).run();

      expect(result.status, MigrationStatus.migrated);
      expect(dayStore.records.single.dateKey, dateKey);
      expect(dayStore.records.single.provider, 'android');
    });

    test(
      'şifreli gün varken cihaz anahtarı yoksa kurtarma durumu döner',
      () async {
        const String dateKey = '2026-11-18';
        final SealedDay sealed = await DayCipher().seal(
          dateKey: dateKey,
          plainText: '[]',
          key: oldKey,
        );
        dayStore.records.add(DayRecord.fromSealed(dateKey, sealed));

        final MigrationResult result = await serviceFor(
          FakeBridge(
            payload: const LegacyPayload(
              backupJson:
                  '{"2026-11-19":[{"id":"x","time":"12:00","text":"Not"}]}',
            ),
          ),
        ).run();

        expect(result.status, MigrationStatus.needsDeviceKeyRecovery);
        expect(result.message, 'LEGACY_DEVICE_KEY_MISSING');
        expect(await preferences.read(LegacyMigrationService.flagKey), isNull);
        // Mevcut şifreli veri ne ezilir ne de silinir.
        expect(dayStore.records, hasLength(1));
        expect(dayStore.records.single.sealed.toJson(), sealed.toJson());
      },
    );

    test('geçersiz tarihli kayıt geçişi durdurur ve bayrak yazılmaz', () async {
      final LegacyPayload payload = LegacyPayload(
        sealedDays: <String, String>{'18-11-2026': '{}'},
        dayKey: oldKey,
      );
      final MigrationResult result = await serviceFor(
        FakeBridge(payload: payload),
      ).run();

      expect(result.status, MigrationStatus.failed);
      expect(result.message, 'LEGACY_DATE_OR_KEY_INVALID');
      expect(await preferences.read(LegacyMigrationService.flagKey), isNull);
      expect(dayStore.records, isEmpty);
    });
  });

  group('Faz 1.5 — WebView köprüsü → mevcut servis', () {
    const String date = '2026-11-18';
    const String webPlain = '[{"id":"a","time":"9:5","text":"Web notu"}]';

    Future<LegacyWebExport> exportWith({
      required FakeKeystoreDecryptor decryptor,
      bool migratedV2 = true,
      bool hasLegacy = true,
      Map<String, String>? localStore,
    }) async {
      final SealedDay sealed = await DayCipher().seal(
        dateKey: date,
        plainText: '[{"id":"a","time":"09:05","text":"Android notu"}]',
        key: oldKey,
      );
      return LegacyWebExport(
        sealedDays: <String, dynamic>{
          date: <String, dynamic>{
            'version': 2,
            'provider': 'web',
            'iv': sealed.iv,
            'data': sealed.data,
          },
        },
        plainDays: <String, String>{date: webPlain},
        localStore: localStore ?? <String, String>{},
        migratedV2: migratedV2,
        hasLegacy: hasLegacy,
      );
    }

    test('web günü JS düz metninden alınıp servise aktarılır', () async {
      final FakeKeystoreDecryptor decryptor = FakeKeystoreDecryptor();
      final LegacyWebExport export = await exportWith(
        decryptor: decryptor,
        localStore: <String, String>{
          CryptoConstants.pinHashStorageKey: _storedPin,
        },
      );
      final LegacyWebConversion conversion = await LegacyWebPayloadConverter(
        decryptor: decryptor,
      ).convert(export, nativeHasLegacy: false);

      expect(conversion.hasLegacy, isTrue);
      expect(conversion.payload.hasUsableData, isTrue);
      expect(decryptor.calls, isEmpty); // web günü native decrypt istemez

      final MigrationResult result = await serviceFor(
        InMemoryLegacyBridge(
          conversion.payload,
          hasLegacy: conversion.hasLegacy,
        ),
      ).run();

      expect(result.status, MigrationStatus.migrated);
      expect(
        await secureStore.read(CryptoConstants.pinHashStorageKey),
        _storedPin,
      );
      expect(
        await preferences.read(LegacyMigrationService.legacyPinKey),
        isNull,
      );
      final String plain = await DayCipher().open(
        dateKey: date,
        sealed: dayStore.records.single.sealed,
        key: (await keyManager.readDayKey())!,
      );
      final Map<String, dynamic> entry =
          (jsonDecode(plain) as List<dynamic>).first as Map<String, dynamic>;
      expect(entry['text'], 'Web notu');
      expect(entry['time'], '09:05'); // v120 "9:5" biçimi normalize edildi
    });

    test('android günü eski Keystore alias ile çözülür', () async {
      final FakeKeystoreDecryptor decryptor = FakeKeystoreDecryptor(
        plain: '[{"id":"b","time":"12:00","text":"Android notu"}]',
      );
      final LegacyWebExport export = await exportWith(decryptor: decryptor);
      final LegacyWebConversion conversion = await LegacyWebPayloadConverter(
        decryptor: decryptor,
      ).convert(export.copyWithProvider('android'), nativeHasLegacy: false);

      expect(decryptor.calls, <String>[date]);
      final MigrationResult result = await serviceFor(
        InMemoryLegacyBridge(
          conversion.payload,
          hasLegacy: conversion.hasLegacy,
        ),
      ).run();
      expect(result.status, MigrationStatus.migrated);
    });

    test('eski XOR günleri migrated_v2 false iken aktarılır', () async {
      final FakeKeystoreDecryptor decryptor = FakeKeystoreDecryptor();
      final LegacyWebExport export = LegacyWebExport(
        legacyEntries: <String, dynamic>{
          date: <dynamic>[
            <String, dynamic>{
              'id': 'x',
              'time': '12:00',
              'text': LegacyXor.encrypt('Çok eski not'),
            },
          ],
        },
        migratedV2: false,
        hasLegacy: true,
      );
      final LegacyWebConversion conversion = await LegacyWebPayloadConverter(
        decryptor: decryptor,
      ).convert(export, nativeHasLegacy: false);

      final MigrationResult result = await serviceFor(
        InMemoryLegacyBridge(
          conversion.payload,
          hasLegacy: conversion.hasLegacy,
        ),
      ).run();

      expect(result.status, MigrationStatus.migrated);
      final String plain = await DayCipher().open(
        dateKey: date,
        sealed: dayStore.records.single.sealed,
        key: (await keyManager.readDayKey())!,
      );
      expect(
        (jsonDecode(plain) as List<dynamic>).first['text'],
        'Çok eski not',
      );
    });

    test('native çözme hatasında bayrak yazılmaz', () async {
      final FakeKeystoreDecryptor decryptor = FakeKeystoreDecryptor(
        shouldFail: true,
      );
      final LegacyWebExport export = await exportWith(decryptor: decryptor);
      final LegacyWebConversion conversion = await LegacyWebPayloadConverter(
        decryptor: decryptor,
      ).convert(export.copyWithProvider('android'), nativeHasLegacy: false);

      expect(conversion.payload.hasUsableData, isFalse);
      final MigrationResult result = await serviceFor(
        InMemoryLegacyBridge(
          conversion.payload,
          hasLegacy: conversion.hasLegacy,
        ),
      ).run();

      expect(result.status, MigrationStatus.needsManualBackup);
      expect(result.message, startsWith('LEGACY_DECRYPT_FAILED:'));
      expect(await preferences.read(LegacyMigrationService.flagKey), isNull);
      expect(dayStore.records, isEmpty);
    });

    test('eski depolama dizini varsa boş export bayrak yazdırmaz', () async {
      final FakeKeystoreDecryptor decryptor = FakeKeystoreDecryptor();
      final LegacyWebConversion conversion = await LegacyWebPayloadConverter(
        decryptor: decryptor,
      ).convert(const LegacyWebExport(), nativeHasLegacy: true);

      expect(conversion.hasLegacy, isTrue);
      final MigrationResult result = await serviceFor(
        InMemoryLegacyBridge(
          conversion.payload,
          hasLegacy: conversion.hasLegacy,
        ),
      ).run();
      expect(result.status, MigrationStatus.needsManualBackup);
      expect(await preferences.read(LegacyMigrationService.flagKey), isNull);
    });

    test('gerçekten eski veri yoksa bayrak yazılır', () async {
      final FakeKeystoreDecryptor decryptor = FakeKeystoreDecryptor();
      final LegacyWebConversion conversion = await LegacyWebPayloadConverter(
        decryptor: decryptor,
      ).convert(const LegacyWebExport(), nativeHasLegacy: false);

      expect(conversion.hasLegacy, isFalse);
      final MigrationResult result = await serviceFor(
        InMemoryLegacyBridge(
          conversion.payload,
          hasLegacy: conversion.hasLegacy,
        ),
      ).run();
      expect(result.status, MigrationStatus.noLegacyData);
      expect(await preferences.read(LegacyMigrationService.flagKey), 'true');
    });

    test(
      'bozuk veya sınır dışı pinRetryAt migrasyonda atlanır ve tanılama üretir',
      () async {
        final FakeKeystoreDecryptor decryptor = FakeKeystoreDecryptor();
        final LegacyWebConversion conversion =
            await LegacyWebPayloadConverter(decryptor: decryptor).convert(
              const LegacyWebExport(
                localStore: <String, String>{
                  CryptoConstants.pinHashStorageKey: _storedPin,
                  CryptoConstants.pinRetryAtKey: '9999999999999999',
                },
                hasLegacy: true,
              ),
              nativeHasLegacy: true,
            );

        expect(
          conversion.payload.preferences.containsKey(
            CryptoConstants.pinRetryAtKey,
          ),
          isFalse,
        );
        expect(conversion.payload.diagnostics, 'LEGACY_INVALID_PIN_RETRY_AT');

        final MigrationResult result = await serviceFor(
          InMemoryLegacyBridge(
            conversion.payload,
            hasLegacy: conversion.hasLegacy,
          ),
        ).run();
        expect(result.status, MigrationStatus.migrated);
        expect(await preferences.read(CryptoConstants.pinRetryAtKey), isNull);
      },
    );
  });

  group('A16 — PIN çakışması kullanıcı seçimi', () {
    final String alternatePin =
        'pbkdf2:${base64.encode(List<int>.filled(16, 1))}:${base64.encode(List<int>.filled(32, 2))}';

    test('çözücü çağrılır ve seçilen PIN uygulanır', () async {
      final LegacyWebPayloadConverter converter = LegacyWebPayloadConverter(
        decryptor: FakeKeystoreDecryptor(),
      );
      final List<String> seen = <String>[];

      final LegacyWebConversion result = await converter.convertMany(
        <LegacyWebExport>[
          const LegacyWebExport(
            hasLegacy: true,
            localStore: <String, String>{
              CryptoConstants.pinHashStorageKey: _storedPin,
            },
          ),
          LegacyWebExport(
            hasLegacy: true,
            localStore: <String, String>{
              CryptoConstants.pinHashStorageKey: alternatePin,
            },
          ),
        ],
        resolvePinConflict: (List<String> candidates) async {
          seen.addAll(candidates);
          return alternatePin;
        },
      );

      expect(seen, <String>[_storedPin, alternatePin]);
      expect(result.payload.pinHash, alternatePin);
      expect(result.payload.diagnostics, 'LEGACY_PIN_CONFLICT_RESOLVED');
    });

    test('çözücü yoksa ilk (HTTPS) PIN korunur', () async {
      final LegacyWebPayloadConverter converter = LegacyWebPayloadConverter(
        decryptor: FakeKeystoreDecryptor(),
      );

      final LegacyWebConversion result = await converter.convertMany(
        <LegacyWebExport>[
          const LegacyWebExport(
            hasLegacy: true,
            localStore: <String, String>{
              CryptoConstants.pinHashStorageKey: _storedPin,
            },
          ),
          LegacyWebExport(
            hasLegacy: true,
            localStore: <String, String>{
              CryptoConstants.pinHashStorageKey: alternatePin,
            },
          ),
        ],
      );

      expect(result.payload.pinHash, _storedPin);
      expect(result.payload.diagnostics, 'LEGACY_PIN_CONFLICT_RESOLVED');
    });
  });
}

extension _LegacyWebExportX on LegacyWebExport {
  LegacyWebExport copyWithProvider(String provider) {
    final Map<String, dynamic> dateRecord = Map<String, dynamic>.from(
      sealedDays.values.single as Map,
    );
    dateRecord['provider'] = provider;
    return LegacyWebExport(
      sealedDays: <String, dynamic>{sealedDays.keys.single: dateRecord},
      plainDays: plainDays,
      errors: errors,
      legacyEntries: legacyEntries,
      localStore: localStore,
      migratedV2: migratedV2,
      hasLegacy: hasLegacy,
      error: error,
    );
  }
}

const String _storedPin =
    'pbkdf2:AAAAAAAAAAAAAAAAAAAAAA==:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';
