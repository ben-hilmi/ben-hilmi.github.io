import 'dart:convert';

import '../../core/constants/crypto_constants.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/ad_constants.dart';
import '../../core/crypto/backup_codec.dart';
import '../../core/crypto/legacy_xor.dart';
import 'legacy_bridge.dart';
import 'legacy_merge.dart';
import '../models/journal_entry.dart';

/// WebView tarafından `http://localhost` origin'inde okunan v120 IndexedDB
/// dökümü. `browser_key` non-extractable olduğu için `web` günlerinin düz metni
/// JS içinde çözülür; `android` günleri ise [LegacyKeystoreDecryptor] ile
/// Dart/native tarafında çözülür.
class LegacyWebExport {
  const LegacyWebExport({
    this.sealedDays = const <String, dynamic>{},
    this.plainDays = const <String, String>{},
    this.errors = const <String, String>{},
    this.legacyEntries = const <String, dynamic>{},
    this.localStore = const <String, String>{},
    this.migratedV2 = false,
    this.hasLegacy = false,
    this.error,
  });

  /// `encrypted_days_v2` → `{dateKey: {version, provider, iv, data}}`
  final Map<String, dynamic> sealedDays;

  /// JS `browser_key` ile çözülmüş `web` günleri → `{dateKey: plainJson}`
  final Map<String, String> plainDays;

  /// JS tarafında çözülemeyen günler. Bunlar varsa hiçbir bayrak yazılmaz.
  final Map<String, String> errors;

  /// `diary_entries_store["user_entries_data"]` → `{dateKey: entries[]}`
  final Map<String, dynamic> legacyEntries;

  /// Eski localStorage (PIN hash vb.).
  final Map<String, String> localStore;

  final bool migratedV2;

  /// JS'in eski veriye rastlayıp rastlamadığı. Native kontrol ile birlikte
  /// kullanılır; yanlış "veri yok" işareti asla yazılmaz.
  final bool hasLegacy;

  final String? error;

  factory LegacyWebExport.fromJson(Map<String, dynamic> json) {
    return LegacyWebExport(
      sealedDays: _map(json['sealedDays']),
      plainDays: _strings(json['plainDays']),
      errors: _strings(json['errors']),
      legacyEntries: _map(json['legacyEntries']),
      localStore: _strings(json['localStore']),
      migratedV2: json['migratedV2'] == true,
      hasLegacy: json['hasLegacy'] == true,
      error: json['error'] as String?,
    );
  }

  static Map<String, dynamic> _map(dynamic value) {
    if (value is! Map) return const <String, dynamic>{};
    return <String, dynamic>{
      for (final MapEntry<Object?, Object?> item in value.entries)
        item.key.toString(): item.value,
    };
  }

  static Map<String, String> _strings(dynamic value) {
    if (value is! Map) return const <String, String>{};
    return <String, String>{
      for (final MapEntry<Object?, Object?> item in value.entries)
        item.key.toString(): item.value?.toString() ?? '',
    };
  }
}

class LegacyWebConversion {
  const LegacyWebConversion({
    required this.payload,
    required this.hasLegacy,
    this.entries,
  });

  final LegacyPayload payload;
  final bool hasLegacy;
  final JournalEntries? entries;
}

/// WebView dökümünü mevcut [LegacyPayload] biçimine çevirir.
///
/// Çıktıdaki `backupJson`, `BackupCodec.decode` tarafından doğrulanabilir düz
/// bir `dateKey → entry[]` haritasıdır; böylece `LegacyMigrationService`
/// değiştirilmeden kullanılır.
class LegacyWebPayloadConverter {
  const LegacyWebPayloadConverter({required this.decryptor});

  final LegacyKeystoreDecryptor decryptor;

  /// HTTPS is authoritative for preferences; both origins retain their notes.
  ///
  /// PIN çakışması migrasyonu **durdurmaz**: adaylar kullanıcıya gösterilir,
  /// [resolvePinConflict] seçimi döndürür. Çözücü yoksa veya geçersiz bir değer
  /// dönerse liste sırasındaki ilk (HTTPS) PIN korunur. Böylece tek bir tercih
  /// farkı yüzünden tüm defter aktarımı bloke edilmez.
  Future<LegacyWebConversion> convertMany(
    List<LegacyWebExport> sources, {
    Future<String?> Function(List<String> candidates)? resolvePinConflict,
  }) async {
    JournalEntries entries = <String, List<JournalEntry>>{};
    final Map<String, String> preferences = <String, String>{};
    final Map<String, String> rewards = <String, String>{};
    final Set<String> skus = <String>{};
    final List<String> pinCandidates = <String>[];
    String? pinConflictDiagnostics;
    bool found = false;
    for (final LegacyWebExport source in sources) {
      final LegacyWebConversion conversion = await convert(
        source,
        nativeHasLegacy: false,
      );
      if (!conversion.hasLegacy) continue;
      final LegacyPayload payload = conversion.payload;
      if (!payload.hasUsableData) return conversion;
      found = true;
      if (payload.pinHash != null && !pinCandidates.contains(payload.pinHash)) {
        pinCandidates.add(payload.pinHash!);
      }
      if (payload.backupJson != null) {
        entries = await mergeLegacyEntries(
          entries,
          BackupCodec.decode(payload.backupJson!).entries,
        );
      }
      for (final MapEntry<String, String> item in payload.preferences.entries) {
        preferences.putIfAbsent(item.key, () => item.value);
      }
      for (final MapEntry<String, String> item in payload.rewardUntil.entries) {
        if ((int.tryParse(item.value) ?? 0) >
            (int.tryParse(rewards[item.key] ?? '') ?? 0)) {
          rewards[item.key] = item.value;
        }
      }
      skus.addAll(payload.purchasedSkus);
    }
    String? chosenPin = pinCandidates.isEmpty ? null : pinCandidates.first;
    if (pinCandidates.length > 1) {
      pinConflictDiagnostics = 'LEGACY_PIN_CONFLICT_RESOLVED';
      final String? resolved = await resolvePinConflict?.call(
        List<String>.unmodifiable(pinCandidates),
      );
      if (resolved != null && pinCandidates.contains(resolved)) {
        chosenPin = resolved;
      }
    }
    return LegacyWebConversion(
      hasLegacy: found,
      payload: LegacyPayload(
        backupJson: found ? BackupCodec.encode(entries) : null,
        pinHash: chosenPin,
        preferences: preferences,
        rewardUntil: rewards,
        purchasedSkus: skus,
        diagnostics: pinConflictDiagnostics,
      ),
    );
  }

  static final RegExp _timePattern = RegExp(r'^(\d{1,2}):(\d{1,2})$');
  static final RegExp _imagePattern = RegExp(
    r'^data:image/(jpeg|png|webp|gif);base64,[A-Za-z0-9+/=\s]+$',
  );
  static const Set<String> _colors = <String>{
    'yellow',
    'red',
    'blue',
    'green',
    'purple',
  };

  Future<LegacyWebConversion> convert(
    LegacyWebExport export, {
    required bool nativeHasLegacy,
    bool encodeBackup = true,
  }) async {
    if (export.error != null) {
      return _conversion(diagnostics: 'WEB_EXPORT_FAILED: ${export.error}');
    }
    if (export.errors.isNotEmpty) {
      return _conversion(
        diagnostics: 'WEB_DECRYPT_FAILED: ${export.errors.keys.join(', ')}',
      );
    }

    final Map<String, List<dynamic>> days = <String, List<dynamic>>{};
    final List<String> failures = <String>[];

    for (final MapEntry<String, dynamic> item in export.sealedDays.entries) {
      final String dateKey = item.key;
      if (!BackupCodec.validDateKey(dateKey)) {
        return _conversion(diagnostics: 'LEGACY_DATE_INVALID');
      }

      final Map<String, dynamic> record = item.value is Map
          ? Map<String, dynamic>.from(item.value as Map)
          : <String, dynamic>{};
      final int version =
          (record['version'] as num?)?.toInt() ?? CryptoConstants.dayVersion;
      if (version != CryptoConstants.dayVersion) {
        failures.add(dateKey);
        continue;
      }

      String? plain;
      if (record['provider'] == CryptoConstants.androidProvider) {
        final String iv = (record['iv'] as String?) ?? '';
        final String data = (record['data'] as String?) ?? '';
        if (iv.isEmpty || data.isEmpty) {
          failures.add(dateKey);
          continue;
        }
        try {
          plain = await decryptor.decrypt(dateKey: dateKey, iv: iv, data: data);
        } on Object {
          failures.add(dateKey);
          continue;
        }
      } else {
        plain = export.plainDays[dateKey];
      }

      if (plain == null) {
        failures.add(dateKey);
        continue;
      }
      final List<dynamic>? entries = _decodeEntries(plain);
      if (entries == null) {
        failures.add(dateKey);
        continue;
      }
      try {
        days[dateKey] = _normalizeEntries(entries);
      } on Object {
        failures.add(dateKey);
      }
    }

    // Before the old v2 commit, both stores may contain unique notes.
    if (!export.migratedV2) {
      final Map<String, dynamic> oldDays = <String, dynamic>{};
      try {
        for (final MapEntry<String, dynamic> item
            in export.legacyEntries.entries) {
          if (!BackupCodec.validDateKey(item.key) || item.value is! List) {
            throw const FormatException('Invalid legacy day');
          }
          oldDays[item.key] = _normalizeEntries(
            (item.value as List).map((dynamic value) {
              if (value is! Map) {
                throw const FormatException('Invalid legacy entry');
              }
              final Map<String, dynamic> entry = Map<String, dynamic>.from(
                value,
              );
              if (entry['text'] is String) {
                entry['text'] = _decodeXor(entry['text'] as String);
              }
              return entry;
            }).toList(),
          );
        }
        final JournalEntries merged = await mergeLegacyEntries(
          BackupCodec.validateBackup(days).entries,
          BackupCodec.validateBackup(oldDays).entries,
        );
        days
          ..clear()
          ..addAll(
            merged.map(
              (String key, List<JournalEntry> value) =>
                  MapEntry<String, List<dynamic>>(
                    key,
                    value.map((JournalEntry e) => e.toJson()).toList(),
                  ),
            ),
          );
      } on Object {
        return _conversion(diagnostics: 'LEGACY_V1_JOURNAL_UNREADABLE');
      }
    }

    // The temporary localStorage journal may contain newer notes than IndexedDB.
    final String? fallback = export.localStore['diary_local_entries'];
    if (fallback != null) {
      try {
        final Object? decoded = jsonDecode(fallback);
        if (decoded is! Map) {
          throw const FormatException('Invalid local journal');
        }
        final Map<String, dynamic> local = <String, dynamic>{};
        for (final MapEntry<dynamic, dynamic> day in decoded.entries) {
          if (!BackupCodec.validDateKey(day.key.toString()) ||
              day.value is! List) {
            throw const FormatException('Invalid local day');
          }
          local[day.key.toString()] = _normalizeEntries(
            (day.value as List).map((dynamic value) {
              if (value is! Map) {
                throw const FormatException('Invalid local entry');
              }
              final Map<String, dynamic> entry = Map<String, dynamic>.from(
                value,
              );
              if (entry['text'] is String) {
                entry['text'] = _decodeXor(entry['text'] as String);
              }
              return entry;
            }).toList(),
          );
        }
        final JournalEntries merged = await mergeLegacyEntries(
          BackupCodec.validateBackup(days).entries,
          BackupCodec.validateBackup(local).entries,
        );
        days
          ..clear()
          ..addAll(
            merged.map(
              (String key, List<JournalEntry> value) =>
                  MapEntry<String, List<dynamic>>(
                    key,
                    value.map((JournalEntry e) => e.toJson()).toList(),
                  ),
            ),
          );
      } on Object {
        return _conversion(diagnostics: 'LEGACY_LOCAL_JOURNAL_UNREADABLE');
      }
    }

    if (failures.isNotEmpty) {
      return _conversion(
        diagnostics: 'LEGACY_DECRYPT_FAILED: ${failures.join(', ')}',
      );
    }

    final Map<String, String> preferences = <String, String>{};
    for (final String key in <String>[
      AppConstants.prefTheme,
      AppConstants.prefLanguage,
      AppConstants.prefNoteAppearance,
      AppConstants.prefLockMode,
      AppConstants.prefLockTimeout,
      AppConstants.prefOnboardedV8,
      AppConstants.prefOnboardedLegacy,
      AppConstants.prefDayHintUntil,
      AppConstants.prefFullCardCadence,
      'memoria_installed_at',
      'memoria_last_ad_shown',
      CryptoConstants.pinFailuresKey,
    ]) {
      if (export.localStore[key] != null) {
        preferences[key] = export.localStore[key]!;
      }
    }
    String? migrationDiagnostics;
    final String? rawRetryAt = export.localStore[CryptoConstants.pinRetryAtKey];
    if (rawRetryAt != null) {
      final int? retryMillis = int.tryParse(rawRetryAt.trim());
      final DateTime now = DateTime.now();
      final int minMillis = now
          .subtract(CryptoConstants.pinLockDuration)
          .millisecondsSinceEpoch;
      final int maxMillis = now
          .add(CryptoConstants.pinLockDuration)
          .millisecondsSinceEpoch;
      if (retryMillis != null &&
          retryMillis >= minMillis &&
          retryMillis <= maxMillis) {
        preferences[CryptoConstants.pinRetryAtKey] = '$retryMillis';
      } else {
        migrationDiagnostics = 'LEGACY_INVALID_PIN_RETRY_AT';
      }
    }
    for (final MapEntry<String, String> alias in <String, String>{
      'diary_sound_enabled': AppConstants.prefSoundEnabled,
      'diary_haptics_enabled': AppConstants.prefHapticsEnabled,
    }.entries) {
      final String? raw =
          export.localStore[alias.key] ?? export.localStore[alias.value];
      if (raw != null) {
        preferences[alias.value] = raw == 'false' || raw == '0' ? '0' : '1';
      }
    }
    final String? hash = export.localStore[CryptoConstants.pinHashStorageKey];
    final String? candidatePin = (hash != null && hash.isNotEmpty)
        ? hash
        : export.localStore[CryptoConstants.legacyPinStorageKey];
    final String? pin = candidatePin == null || candidatePin.isEmpty
        ? null
        : candidatePin;
    final Map<String, String> rewards = <String, String>{
      for (final String key in AppConstants.prefRewardUntilKeys)
        if (int.tryParse(export.localStore[key] ?? '') != null)
          key: export.localStore[key]!,
    };
    final Set<String> purchased = <String>{
      if (export.localStore['memoria_forest_owned_v1'] == 'true')
        AdConstants.sageSku,
      if (export.localStore['memoria_blossom_owned_v1'] == 'true')
        AdConstants.blossomSku,
    };
    final bool hasLegacy =
        (nativeHasLegacy || export.hasLegacy) ||
        days.isNotEmpty ||
        preferences.isNotEmpty ||
        pin != null ||
        rewards.isNotEmpty ||
        purchased.isNotEmpty;
    if (!hasLegacy) {
      // Gerçekten eski veri yok: servis bayrağı yazar, normal açılış yapılır.
      return const LegacyWebConversion(
        payload: LegacyPayload(diagnostics: 'NO_LEGACY_DATA'),
        hasLegacy: false,
      );
    }
    if (days.isEmpty &&
        pin == null &&
        preferences.isEmpty &&
        rewards.isEmpty &&
        purchased.isEmpty &&
        (nativeHasLegacy || export.hasLegacy)) {
      // Eski depolama var ama okunamadı: bayrak yazılmaz, yedek yolu önerilir.
      return _conversion(diagnostics: 'LEGACY_DATA_EMPTY');
    }

    return LegacyWebConversion(
      payload: LegacyPayload(
        backupJson: encodeBackup ? jsonEncode(days) : null,
        pinHash: pin,
        preferences: preferences,
        rewardUntil: rewards,
        purchasedSkus: purchased,
        diagnostics: migrationDiagnostics,
      ),
      hasLegacy: true,
      entries: encodeBackup ? null : BackupCodec.validateBackup(days).entries,
    );
  }

  LegacyWebConversion _conversion({required String diagnostics}) {
    // Hata durumunda `hasLegacy` daima true: servis "veri yok" sanıp bayrağı
    // yazmasın, kullanıcıya yedek içe aktarma yolu sunsun.
    return LegacyWebConversion(
      payload: LegacyPayload(diagnostics: diagnostics),
      hasLegacy: true,
    );
  }

  static List<dynamic>? _decodeEntries(String plain) {
    try {
      final Object? decoded = jsonDecode(plain);
      return decoded is List ? List<dynamic>.from(decoded) : null;
    } on Object {
      return null;
    }
  }

  /// v120 kayıtları Flutter'ın daha katı yedek doğrulayıcısına uyarlanır.
  /// Geçersiz bir alan yüzünden tüm defterin aktarımı başarısız olmaz.
  static List<dynamic> _normalizeEntries(List<dynamic> raw) {
    final List<dynamic> out = <dynamic>[];
    for (final dynamic value in raw) {
      if (value is! Map) throw const FormatException('Invalid legacy entry');
      final Map<String, dynamic> entry = Map<String, dynamic>.from(value);
      entry['id'] ??= 'legacy-${out.length}';

      final String time = (entry['time'] as String?)?.trim() ?? '';
      final Match? match = _timePattern.firstMatch(time);
      if (match != null) {
        final int hour = int.parse(match.group(1)!);
        final int minute = int.parse(match.group(2)!);
        entry['time'] = (hour <= 23 && minute <= 59)
            ? '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}'
            : '12:00';
      } else {
        entry['time'] = '12:00';
      }

      entry['text'] = (entry['text'] as Object?)?.toString() ?? '';

      final Object? image = entry['image'];
      if (image is String && image.isNotEmpty) {
        final String trimmed = image.trim();
        if (_imagePattern.hasMatch(trimmed)) {
          entry['image'] = trimmed;
        } else {
          throw const FormatException(
            'Unsupported legacy image; source preserved',
          );
        }
      } else if (image == '') {
        entry.remove('image');
      } else if (image != null) {
        throw const FormatException('Invalid legacy image; source preserved');
      }

      if (entry['mood'] is! String) entry.remove('mood');
      if (entry['color'] is! String || !_colors.contains(entry['color'])) {
        entry.remove('color');
      }
      if (entry['favorite'] is! bool) entry.remove('favorite');
      final Object? tags = entry['tags'];
      if (tags is! List ||
          tags.length > 20 ||
          tags.any((Object? tag) => tag is! String || tag.length > 40)) {
        entry.remove('tags');
      }

      out.add(entry);
    }
    return out;
  }

  static String _decodeXor(String value) {
    try {
      return LegacyXor.decrypt(value);
    } on Object {
      // Düz metin zaten taşınmış olabilir; olduğu gibi koru.
      return value;
    }
  }
}
