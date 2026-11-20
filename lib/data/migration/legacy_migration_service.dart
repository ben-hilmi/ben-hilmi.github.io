import 'dart:convert';

import '../../core/constants/app_constants.dart';
import '../../core/constants/crypto_constants.dart';
import '../../core/crypto/aes_gcm.dart';
import '../../core/crypto/backup_codec.dart';
import '../../core/crypto/key_manager.dart';
import '../datasources/local_database.dart';
import '../datasources/preferences.dart';
import '../models/day_record.dart';
import '../models/journal_entry.dart';
import 'legacy_bridge.dart';

enum MigrationStatus {
  alreadyDone,
  noLegacyData,
  migrated,
  needsManualBackup,
  failed,
}

class MigrationResult {
  const MigrationResult(
    this.status, {
    this.migratedDays = 0,
    this.message,
  });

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

/// v120 → Flutter veri aktarımı.
///
/// Kurallar:
///  - Yalnızca bir kez çalışır; bayrak yazılmadan tekrar denenebilir.
///  - Eski veri silinmez.
///  - Köprü veriyi okuyamazsa `needsManualBackup` döner; kullanıcıya JSON
///    yedeği içe aktarma yolu gösterilir. Veri sessizce kaybedilmez.
class LegacyMigrationService {
  LegacyMigrationService({
    required this.bridge,
    required this.preferences,
    required this.dayStore,
    required this.keyManager,
  });

  final LegacyBridge bridge;
  final PreferencesStore preferences;
  final DayStore dayStore;
  final KeyManager keyManager;

  static const String flagKey = AppConstants.prefMigratedV3;
  static const String legacyPinKey = CryptoConstants.pinHashStorageKey;

  Future<MigrationResult> run() async {
    if (await preferences.read(flagKey) == 'true') {
      return const MigrationResult(MigrationStatus.alreadyDone);
    }

    try {
      final bool hasLegacy = await bridge.hasLegacyData();
      if (!hasLegacy) {
        await preferences.write(flagKey, 'true');
        return const MigrationResult(MigrationStatus.noLegacyData);
      }

      final LegacyPayload payload = await bridge.readLegacyPayload();
      if (!payload.hasUsableData) {
        return MigrationResult(
          MigrationStatus.needsManualBackup,
          message: payload.diagnostics ?? 'LEGACY_DATA_UNREADABLE',
        );
      }

      final JournalEntries entries;
      if (payload.backupJson != null && payload.backupJson!.isNotEmpty) {
        entries = BackupCodec.decode(payload.backupJson!).entries;
      } else {
        entries = await _openSealedDays(payload);
      }

      if (entries.isEmpty) {
        return const MigrationResult(
          MigrationStatus.needsManualBackup,
          message: 'LEGACY_DATA_EMPTY',
        );
      }

      await _persist(entries);
      if (payload.pinHash != null && payload.pinHash!.isNotEmpty) {
        await preferences.write(legacyPinKey, payload.pinHash!);
      }
      await preferences.write(flagKey, 'true');
      return MigrationResult(
        MigrationStatus.migrated,
        migratedDays: entries.length,
      );
    } on BackupException catch (error) {
      return MigrationResult(
        MigrationStatus.failed,
        message: error.message,
      );
    } on LegacyUnsupportedException catch (error) {
      return MigrationResult(
        MigrationStatus.needsManualBackup,
        message: error.message,
      );
    } on Exception catch (error) {
      // Platform hatası: bayrak yazılmaz, kullanıcı tekrar deneyebilir.
      return MigrationResult(MigrationStatus.failed, message: error.toString());
    }
  }

  Future<JournalEntries> _openSealedDays(LegacyPayload payload) async {
    final List<int> key = payload.dayKey!;
    final DayCipher cipher = DayCipher();
    final JournalEntries entries = <String, List<JournalEntry>>{};

    for (final MapEntry<String, String> item in payload.sealedDays!.entries) {
      final String dateKey = item.key;
      if (!BackupCodec.validDateKey(dateKey)) continue;
      final Map<String, dynamic> json =
          jsonDecode(item.value) as Map<String, dynamic>;
      final String plain = await cipher.open(
        dateKey: dateKey,
        sealed: SealedDay.fromJson(json),
        key: key,
      );
      entries[dateKey] = BackupCodec.decodeDayEntries(dateKey, plain);
    }
    return entries;
  }

  Future<void> _persist(JournalEntries entries) async {
    final List<int> key = await keyManager.getOrCreateDayKey();
    final DayCipher cipher = DayCipher();

    for (final MapEntry<String, List<JournalEntry>> item in entries.entries) {
      final String dateKey = item.key;
      if (!BackupCodec.validDateKey(dateKey)) continue;
      final String plain = jsonEncode(
        item.value.map((JournalEntry entry) => entry.toJson()).toList(),
      );
      final SealedDay sealed = await cipher.seal(
        dateKey: dateKey,
        plainText: plain,
        key: key,
        provider: CryptoConstants.androidProvider,
      );
      await dayStore.upsertDay(DayRecord.fromSealed(dateKey, sealed));
    }
  }
}
