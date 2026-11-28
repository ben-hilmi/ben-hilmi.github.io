import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../../core/constants/ad_constants.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/crypto_constants.dart';
import '../../core/crypto/aes_gcm.dart';
import '../../core/crypto/backup_codec.dart';
import '../../core/crypto/day_key_missing_exception.dart';
import '../../core/crypto/key_manager.dart';
import '../../core/crypto/pbkdf2.dart';
import '../datasources/local_database.dart';
import '../datasources/journal_photos.dart';
import '../datasources/preferences.dart';
import '../datasources/secure_storage.dart';
import '../models/day_record.dart';
import '../models/journal_entry.dart';
import '../repositories/iap_repository_impl.dart';
import 'legacy_bridge.dart';
import 'legacy_merge.dart';

enum MigrationStatus {
  alreadyDone,
  noLegacyData,
  migrated,
  needsManualBackup,
  needsDeviceKeyRecovery,
  failed,
}

class MigrationResult {
  const MigrationResult(this.status, {this.migratedDays = 0, this.message});
  final MigrationStatus status;
  final int migratedDays;
  final String? message;
  bool get isSuccess =>
      status == MigrationStatus.migrated ||
      status == MigrationStatus.noLegacyData ||
      status == MigrationStatus.alreadyDone;
  @override
  String toString() =>
      'MigrationResult($status, days: $migratedDays, message: $message)';
}

/// Notes and encrypted recovery metadata commit together. Cross-store writes
/// replay after an interruption; legacy stores and keys are never changed.
class LegacyMigrationService {
  LegacyMigrationService({
    required this.bridge,
    required this.preferences,
    required this.dayStore,
    required this.keyManager,
    this.secureStore,
  });
  final LegacyBridge bridge;
  final PreferencesStore preferences;
  final DayStore dayStore;
  final KeyManager keyManager;
  final SecureKeyValueStore? secureStore;
  static const String flagKey = AppConstants.prefLegacyMigrationComplete;
  static const String legacyPinKey = CryptoConstants.pinHashStorageKey;
  static const String recoveryKey = 'legacy_migration_commit_v2';
  static const String _recoveryAad = 'memoria-legacy-migration:v2';

  Future<List<int>> _migrationKey(LargeJournalStore store) async {
    final List<int>? key = await keyManager.readValidDayKey();
    if (key != null) return key;
    if (await store.hasDays() ||
        await store.hasDays(staged: true) ||
        await store.getMeta(CryptoConstants.extrasAad) != null) {
      throw const DayKeyMissingException();
    }
    return keyManager.getOrCreateDayKey();
  }

  Future<void> stageDay(
    LargeJournalStore store,
    String date,
    List<JournalEntry> incoming,
  ) async {
    final List<int> key = await _migrationKey(store);
    final DayCipher cipher = DayCipher();
    final DayRecord? current =
        await store.readDay(date, staged: true) ?? await store.readDay(date);
    final List<JournalEntry> existing = current == null
        ? <JournalEntry>[]
        : JournalPhotos.decodeDay(
            date,
            await cipher.open(dateKey: date, sealed: current.sealed, key: key),
          );
    final PreparedPhotoDay old = await JournalPhotos.prepare(
      existing,
      store,
      key,
    );
    final PreparedPhotoDay next = await JournalPhotos.prepare(
      incoming,
      store,
      key,
    );
    final JournalEntries merged = await mergeLegacyEntries(
      <String, List<JournalEntry>>{date: old.entries},
      <String, List<JournalEntry>>{date: next.entries},
    );
    final SealedDay sealed = await cipher.seal(
      dateKey: date,
      plainText: jsonEncode(
        merged[date]!.map((JournalEntry entry) => entry.toJson()).toList(),
      ),
      key: key,
      provider: CryptoConstants.androidProvider,
    );
    await store.writeDayWithPhotos(
      DayRecord.fromSealed(date, sealed),
      <String, SealedDay>{...old.photos, ...next.photos},
      staged: true,
    );
  }

  Future<MigrationResult> commitStaged(
    LargeJournalStore store,
    LegacyPayload payload, {
    String? pinOverride,
  }) async {
    final List<int> key = await _migrationKey(store);
    final Map<String, String> checks = <String, String>{};
    await for (final DayRecord record in store.scanStagedDays()) {
      checks[record.dateKey] = await _digest(record);
    }
    final String recovery = await _makeRecovery(
      payload,
      checks.length,
      checks,
      key,
      pinOverride: pinOverride,
    );
    await store.commitStagedDays(<String, String>{recoveryKey: recovery});
    return _resume(recovery);
  }

  Future<String> _makeRecovery(
    LegacyPayload payload,
    int days,
    Map<String, String> checks,
    List<int> key, {
    String? pinOverride,
  }) async {
    final String? pin = pinOverride ?? payload.pinHash;
    if (pin != null && pin.isNotEmpty) _validatePin(pin);
    final String? protectedPin = pin == null || pin.isEmpty
        ? null
        : pin.startsWith('${CryptoConstants.pinPrefix}:')
        ? pin
        : await PinHasher().hash(pin);
    final SealedDay sealed = await DayCipher().seal(
      dateKey: _recoveryAad,
      plainText: jsonEncode(<String, Object?>{
        'version': 2,
        'days': days,
        'checks': checks,
        'pinHash': protectedPin,
        'preferences': payload.preferences,
        'rewardUntil': payload.rewardUntil,
        'purchasedSkus': payload.purchasedSkus.toList(),
      }),
      key: key,
    );
    return jsonEncode(sealed.toJson());
  }

  Future<MigrationResult> run() async {
    try {
      if (await preferences.read(flagKey) == 'true') {
        return const MigrationResult(MigrationStatus.alreadyDone);
      }
      final String? pending = await dayStore.getMeta(recoveryKey);
      if (pending != null) return await _resume(pending);
      if (!await bridge.hasLegacyData()) {
        await _markComplete();
        return const MigrationResult(MigrationStatus.noLegacyData);
      }
      final LegacyPayload payload = await bridge.readLegacyPayload();
      if (!payload.hasUsableData) {
        return MigrationResult(
          MigrationStatus.needsManualBackup,
          message: payload.diagnostics ?? 'LEGACY_DATA_UNREADABLE',
        );
      }
      final JournalEntries incoming = payload.backupJson != null
          ? BackupCodec.decode(payload.backupJson!).entries
          : await _openSealedDays(payload);
      final DayStore store = dayStore;
      if (store is LargeJournalStore) {
        await store.clearStagedDays();
        for (final MapEntry<String, List<JournalEntry>> day
            in incoming.entries) {
          await stageDay(store, day.key, day.value);
        }
        return await commitStaged(store, payload);
      }
      final Map<String, DayRecord> existingRows = await store.readAllDays();
      final List<int>? existingKey = await keyManager.readValidDayKey();
      if (existingKey == null &&
          (existingRows.isNotEmpty ||
              await dayStore.getMeta(CryptoConstants.extrasAad) != null)) {
        throw const DayKeyMissingException();
      }
      final List<int> key = existingKey ?? await keyManager.getOrCreateDayKey();
      final DayCipher cipher = DayCipher();
      final JournalEntries existing = <String, List<JournalEntry>>{};
      for (final MapEntry<String, DayRecord> item in existingRows.entries) {
        final String plain = await cipher.open(
          dateKey: item.key,
          sealed: item.value.sealed,
          key: key,
        );
        existing[item.key] = BackupCodec.decodeDayEntries(item.key, plain);
      }
      final JournalEntries merged = await mergeLegacyEntries(
        existing,
        incoming,
      );
      final Map<String, DayRecord> records = <String, DayRecord>{};
      final Map<String, String> checks = <String, String>{};
      for (final MapEntry<String, List<JournalEntry>> item in merged.entries) {
        final SealedDay sealed = await cipher.seal(
          dateKey: item.key,
          plainText: jsonEncode(
            item.value.map((JournalEntry e) => e.toJson()).toList(),
          ),
          key: key,
          provider: CryptoConstants.androidProvider,
        );
        final DayRecord record = DayRecord.fromSealed(item.key, sealed);
        records[item.key] = record;
        checks[item.key] = await _digest(record);
      }
      final String recovery = await _makeRecovery(
        payload,
        incoming.length,
        checks,
        key,
      );
      if (store is TransactionalDayStore) {
        await store.commitDays(records, <String, String>{
          recoveryKey: recovery,
        });
      } else {
        for (final DayRecord record in records.values) {
          await store.upsertDay(record);
        }
        await store.setMeta(recoveryKey, recovery);
      }
      return await _resume(recovery);
    } on DayKeyMissingException {
      return const MigrationResult(
        MigrationStatus.needsDeviceKeyRecovery,
        message: 'LEGACY_DEVICE_KEY_MISSING',
      );
    } on Object catch (error) {
      return MigrationResult(
        MigrationStatus.failed,
        message: error is BackupException
            ? error.message
            : error is LegacyUnsupportedException
            ? error.message
            : 'LEGACY_MIGRATION_INTERRUPTED',
      );
    }
  }

  Future<String> _digest(DayRecord record) async => base64.encode(
    (await Sha256().hash(utf8.encode(jsonEncode(record.toJson())))).bytes,
  );

  Future<MigrationResult> _resume(String recovery) async {
    final List<int>? key = await keyManager.readValidDayKey();
    if (key == null) throw const DayKeyMissingException();
    final String plain = await DayCipher().open(
      dateKey: _recoveryAad,
      sealed: SealedDay.fromJson(jsonDecode(recovery) as Map<String, dynamic>),
      key: key,
    );
    final Map<String, dynamic> state =
        jsonDecode(plain) as Map<String, dynamic>;
    if (state['version'] != 2) {
      throw const LegacyUnsupportedException('LEGACY_RECOVERY_VERSION');
    }
    final DayStore store = dayStore;
    final Map<String, DayRecord>? rows = store is LargeJournalStore
        ? null
        : await store.readAllDays();
    for (final MapEntry<String, dynamic> check
        in (state['checks'] as Map<String, dynamic>).entries) {
      final DayRecord? record = store is LargeJournalStore
          ? await store.readDay(check.key)
          : rows![check.key];
      if (record == null || await _digest(record) != check.value) {
        throw const LegacyUnsupportedException(
          'LEGACY_COMMIT_VERIFICATION_FAILED',
        );
      }
    }
    final String? pin = state['pinHash'] as String?;
    if (pin != null) {
      // GÜVENLİK: PIN hash'i asla SharedPreferences'a yazılmaz. Eski
      // sürümlerden kalan düz metin kopya varsa okunur, güvenli depoya
      // taşınır ve hemen silinir.
      final SecureKeyValueStore? store = secureStore;
      if (store == null) {
        throw const LegacyUnsupportedException('LEGACY_SECURE_STORE_REQUIRED');
      }
      final String? stored = await store.read(
        CryptoConstants.pinHashStorageKey,
      );
      if (stored == null || stored.isEmpty) {
        await store.write(CryptoConstants.pinHashStorageKey, pin);
      }
      for (final String legacyKey in <String>[
        CryptoConstants.pinHashStorageKey,
        CryptoConstants.legacyPinStorageKey,
      ]) {
        if (await preferences.read(legacyKey) != null) {
          await preferences.remove(legacyKey);
        }
      }
    }
    final Map<String, dynamic> oldPreferences =
        state['preferences'] as Map<String, dynamic>;
    for (final MapEntry<String, dynamic> item in oldPreferences.entries) {
      if (item.key == CryptoConstants.pinRetryAtKey) {
        final int? retryMillis = int.tryParse('${item.value}'.trim());
        final DateTime now = DateTime.now();
        final int minMillis = now
            .subtract(CryptoConstants.pinLockDuration)
            .millisecondsSinceEpoch;
        final int maxMillis = now
            .add(CryptoConstants.pinLockDuration)
            .millisecondsSinceEpoch;
        if (retryMillis == null ||
            retryMillis < minMillis ||
            retryMillis > maxMillis) {
          continue;
        }
      }
      if (await preferences.read(item.key) == null) {
        await preferences.write(item.key, item.value as String);
      }
    }
    if (pin != null &&
        await preferences.read(AppConstants.prefLockMode) == null) {
      await preferences.write(AppConstants.prefLockMode, 'pin');
    }
    final Map<String, dynamic> rewards =
        state['rewardUntil'] as Map<String, dynamic>;
    if (rewards.isNotEmpty && secureStore == null) {
      throw const LegacyUnsupportedException('LEGACY_SECURE_STORE_REQUIRED');
    }
    for (final MapEntry<String, dynamic> item in rewards.entries) {
      // Tek bir bozuk ödül değeri tüm geçişi çökertmesin; ayrıştırılamayan
      // süre geçersiz sayılır ve yazılmaz.
      final int? incoming = int.tryParse(item.value?.toString() ?? '');
      if (incoming == null) continue;
      final int current =
          int.tryParse(await secureStore!.read(item.key) ?? '') ?? 0;
      if (incoming > current) {
        await secureStore!.write(item.key, incoming.toString());
      }
    }
    final String? raw = await preferences.read(AppConstants.prefPurchasedSkus);
    Object? parsed;
    if (raw != null && raw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is List) {
          parsed = decoded;
        } else if (decoded is Map && decoded['skus'] is List) {
          parsed = decoded['skus'];
        } else {
          throw const FormatException('Invalid cached rights');
        }
      } on FormatException {
        if (secureStore == null) {
          throw const LegacyUnsupportedException(
            'LEGACY_RIGHTS_RECOVERY_REQUIRED',
          );
        }
        await secureStore!.write('memoria_purchased_skus_recovery_v1', raw);
      }
    }
    final Set<String> skus = <String>{
      if (parsed is List)
        ...parsed.whereType<String>().where(AdConstants.premiumSkus.contains),
      ...(state['purchasedSkus'] as List).cast<String>().where(
        AdConstants.premiumSkus.contains,
      ),
    };
    if (skus.isNotEmpty) {
      if (secureStore != null) {
        await StoreIapRepository.persistSignedCache(
          preferences,
          secureStore!,
          skus,
        );
      } else {
        final List<String> sorted = skus.toList()..sort();
        await preferences.write(
          AppConstants.prefPurchasedSkus,
          jsonEncode(sorted),
        );
      }
    }
    await _markComplete();
    return MigrationResult(
      MigrationStatus.migrated,
      migratedDays: state['days'] as int,
    );
  }

  Future<void> _markComplete() async {
    await preferences.write(AppConstants.prefMigratedV3, 'true');
    await preferences.write(flagKey, 'true');
  }

  static void _validatePin(String pin) {
    if (!pin.startsWith('${CryptoConstants.pinPrefix}:')) {
      if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
        throw const LegacyUnsupportedException('LEGACY_PIN_INVALID');
      }
      return;
    }
    final List<String> parts = pin.split(':');
    try {
      if (parts.length != 3 ||
          base64.decode(parts[1]).length != CryptoConstants.pinSaltBytes ||
          base64.decode(parts[2]).length != CryptoConstants.pinKeyBits ~/ 8) {
        throw const FormatException('Invalid PIN hash');
      }
    } on FormatException {
      throw const LegacyUnsupportedException('LEGACY_PIN_HASH_INVALID');
    }
  }

  Future<JournalEntries> _openSealedDays(LegacyPayload payload) async {
    final JournalEntries result = <String, List<JournalEntry>>{};
    for (final MapEntry<String, String> item
        in (payload.sealedDays ?? <String, String>{}).entries) {
      if (!BackupCodec.validDateKey(item.key) || payload.dayKey == null) {
        throw const InvalidBackupException('LEGACY_DATE_OR_KEY_INVALID');
      }
      final String plain = await DayCipher().open(
        dateKey: item.key,
        sealed: SealedDay.fromJson(
          jsonDecode(item.value) as Map<String, dynamic>,
        ),
        key: payload.dayKey!,
      );
      result[item.key] = BackupCodec.decodeDayEntries(item.key, plain);
    }
    return result;
  }
}
