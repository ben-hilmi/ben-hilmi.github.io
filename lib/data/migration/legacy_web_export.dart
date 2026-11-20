import 'dart:convert';

import '../../core/constants/crypto_constants.dart';
import '../../core/crypto/backup_codec.dart';
import '../../core/crypto/legacy_xor.dart';
import 'legacy_bridge.dart';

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
  });

  final LegacyPayload payload;
  final bool hasLegacy;
}

/// WebView dökümünü mevcut [LegacyPayload] biçimine çevirir.
///
/// Çıktıdaki `backupJson`, `BackupCodec.decode` tarafından doğrulanabilir düz
/// bir `dateKey → entry[]` haritasıdır; böylece `LegacyMigrationService`
/// değiştirilmeden kullanılır.
class LegacyWebPayloadConverter {
  const LegacyWebPayloadConverter({required this.decryptor});

  final LegacyKeystoreDecryptor decryptor;

  static final RegExp _timePattern = RegExp(r'^(\d{1,2}):(\d{1,2})$');
  static final RegExp _imagePattern =
      RegExp(r'^data:image/(jpeg|png|webp|gif);base64,[A-Za-z0-9+/=\s]+$');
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
  }) async {
    if (export.error != null) {
      return _conversion(
        diagnostics: 'WEB_EXPORT_FAILED: ${export.error}',
      );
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
      if (!BackupCodec.validDateKey(dateKey)) continue;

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
          plain = await decryptor.decrypt(
            dateKey: dateKey,
            iv: iv,
            data: data,
          );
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
      days[dateKey] = _normalizeEntries(entries);
    }

    // `migrated_v2` false ise XOR katmanı hâlâ tek kaynak olabilir.
    if (!export.migratedV2) {
      for (final MapEntry<String, dynamic> item
          in export.legacyEntries.entries) {
        final String dateKey = item.key;
        if (days.containsKey(dateKey) || !BackupCodec.validDateKey(dateKey)) {
          continue;
        }
        final List<dynamic> raw = item.value is List
            ? List<dynamic>.from(item.value as List)
            : <dynamic>[];
        if (raw.isEmpty) continue;

        final List<dynamic> decoded = <dynamic>[];
        for (final dynamic value in raw) {
          if (value is! Map) continue;
          final Map<String, dynamic> entry = Map<String, dynamic>.from(value);
          final Object? text = entry['text'];
          if (text is String) entry['text'] = _decodeXor(text);
          decoded.add(entry);
        }
        if (decoded.isNotEmpty) days[dateKey] = _normalizeEntries(decoded);
      }
    }

    if (failures.isNotEmpty) {
      return _conversion(
        diagnostics: 'LEGACY_DECRYPT_FAILED: ${failures.join(', ')}',
      );
    }

    final bool hasLegacy =
        export.hasLegacy || nativeHasLegacy || days.isNotEmpty;
    if (!hasLegacy) {
      // Gerçekten eski veri yok: servis bayrağı yazar, normal açılış yapılır.
      return const LegacyWebConversion(
        payload: LegacyPayload(diagnostics: 'NO_LEGACY_DATA'),
        hasLegacy: false,
      );
    }
    if (days.isEmpty) {
      // Eski depolama var ama okunamadı: bayrak yazılmaz, yedek yolu önerilir.
      return _conversion(diagnostics: 'LEGACY_DATA_EMPTY');
    }

    return LegacyWebConversion(
      payload: LegacyPayload(
        backupJson: jsonEncode(days),
        pinHash: export.localStore[CryptoConstants.pinHashStorageKey],
      ),
      hasLegacy: true,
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
      if (value is! Map) continue;
      final Map<String, dynamic> entry = Map<String, dynamic>.from(value);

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
          entry.remove('image');
        }
      } else if (image != null) {
        entry.remove('image');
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
