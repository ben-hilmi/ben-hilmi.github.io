import 'package:flutter/services.dart';

/// Eski uygulamadan okunabilen veri paketi.
///
/// `backupJson` varsa v120 düz JSON yedeği kullanılır. `sealedDays` +
/// `dayKey` varsa şifreli günler doğrudan çözülür. Hiçbiri yoksa migrasyon
/// başarısız sayılmaz; kullanıcıya yedek içe aktarma yolu gösterilir.
class LegacyPayload {
  const LegacyPayload({
    this.backupJson,
    this.sealedDays,
    this.dayKey,
    this.pinHash,
    this.diagnostics,
    this.preferences = const <String, String>{},
    this.rewardUntil = const <String, String>{},
    this.purchasedSkus = const <String>{},
  });

  final String? backupJson;
  final Map<String, String>? sealedDays;
  final List<int>? dayKey;
  final String? pinHash;
  final String? diagnostics;
  final Map<String, String> preferences;
  final Map<String, String> rewardUntil;
  final Set<String> purchasedSkus;

  bool get hasUsableData =>
      (backupJson != null && backupJson!.isNotEmpty) ||
      (sealedDays != null && sealedDays!.isNotEmpty && dayKey != null) ||
      pinHash != null ||
      preferences.isNotEmpty ||
      rewardUntil.isNotEmpty ||
      purchasedSkus.isNotEmpty;
}

class LegacyUnsupportedException implements Exception {
  const LegacyUnsupportedException(this.message);

  final String message;

  @override
  String toString() => 'LegacyUnsupportedException: $message';
}

/// Flutter ↔ eski Capacitor verisi arasındaki köprü sözleşmesi.
abstract interface class LegacyBridge {
  Future<bool> hasLegacyData();
  Future<LegacyPayload> readLegacyPayload();
}

/// Android tarafı henüz doğrulanmadığında kullanılan güvenli uygulama.
/// Veri yok sayılmaz; `needsManualBackup` durumuna yol açar.
class UnavailableLegacyBridge implements LegacyBridge {
  const UnavailableLegacyBridge();

  static const String reason = 'LEGACY_BRIDGE_UNAVAILABLE';

  @override
  Future<bool> hasLegacyData() async => false;

  @override
  Future<LegacyPayload> readLegacyPayload() async =>
      const LegacyPayload(diagnostics: reason);
}

/// Gerçek cihazda Kotlin tarafı bağlandığında kullanılır.
class MethodChannelLegacyBridge implements LegacyBridge {
  static const MethodChannel _channel = MethodChannel(
    'com.memoriacards.app/legacy',
  );

  @override
  Future<bool> hasLegacyData() async {
    final bool? result = await _channel.invokeMethod<bool>('hasLegacyData');
    return result ?? false;
  }

  @override
  Future<LegacyPayload> readLegacyPayload() async {
    final Map<dynamic, dynamic>? raw = await _channel
        .invokeMapMethod<dynamic, dynamic>('readLegacyPayload');
    if (raw == null) {
      throw const LegacyUnsupportedException('Bridge returned no payload.');
    }

    final Object? rawKey = raw['dayKey'];
    List<int>? dayKey;
    if (rawKey is List) {
      dayKey = rawKey
          .map((Object? value) => (value as num).toInt())
          .toList(growable: false);
    }

    final Object? rawDays = raw['sealedDays'];
    final Map<String, String>? sealedDays = rawDays is Map
        ? <String, String>{
            for (final MapEntry<dynamic, dynamic> item in rawDays.entries)
              item.key.toString(): item.value.toString(),
          }
        : null;

    // Bu alanlar LegacyPayload sözleşmesinin parçasıdır; köprü onları okumazsa
    // tercihler, ödül süreleri ve satın alınan SKU'lar sessizce kaybolur.
    final Object? rawPreferences = raw['preferences'];
    final Map<String, String> preferences = rawPreferences is Map
        ? <String, String>{
            for (final MapEntry<dynamic, dynamic> item
                in rawPreferences.entries)
              item.key.toString(): item.value?.toString() ?? '',
          }
        : const <String, String>{};

    final Object? rawRewards = raw['rewardUntil'];
    final Map<String, String> rewardUntil = rawRewards is Map
        ? <String, String>{
            for (final MapEntry<dynamic, dynamic> item in rawRewards.entries)
              item.key.toString(): item.value?.toString() ?? '',
          }
        : const <String, String>{};

    final Object? rawSkus = raw['purchasedSkus'];
    final Set<String> purchasedSkus = rawSkus is List
        ? rawSkus.map((Object? value) => value.toString()).toSet()
        : const <String>{};

    return LegacyPayload(
      backupJson: raw['backupJson'] as String?,
      sealedDays: sealedDays,
      dayKey: dayKey,
      pinHash: raw['pinHash'] as String?,
      diagnostics: raw['diagnostics'] as String?,
      preferences: preferences,
      rewardUntil: rewardUntil,
      purchasedSkus: purchasedSkus,
    );
  }
}

/// WebView export'u tamamlandıktan sonra mevcut `LegacyMigrationService`'e
/// beslenen statik köprü. Servis/registry hiçbir şekilde değiştirilmez.
class InMemoryLegacyBridge implements LegacyBridge {
  const InMemoryLegacyBridge(this.payload, {this.hasLegacy = true});

  final LegacyPayload payload;

  /// `false` ise servis bayrağı yazar ve normal açılış yapılır (gerçekten eski
  /// veri yok). `true` ve payload okunamazsa bayrak yazılmaz; kullanıcıya yedek
  /// içe aktarma yolu gösterilir.
  final bool hasLegacy;

  @override
  Future<bool> hasLegacyData() async => hasLegacy;

  @override
  Future<LegacyPayload> readLegacyPayload() async => payload;
}

/// Eski Android Keystore alias'ı (`memoria_journal_v2`) ile şifrelenmiş gün
/// kayıtlarını açan köprü. Anahtar cihazdan çıkarılmaz; yalnızca decrypt yapılır.
abstract interface class LegacyKeystoreDecryptor {
  /// WebView daha oluşturulmadan çağrılır; eski Capacitor depolama dizinlerinin
  /// varlığını bildirir. Şüphe halinde `true` dönmelidir (bayrak yazılmasın).
  Future<bool> hasLegacyWebViewData();

  Future<String> decrypt({
    required String dateKey,
    required String iv,
    required String data,
  });
}

class MethodChannelLegacyKeystoreDecryptor implements LegacyKeystoreDecryptor {
  const MethodChannelLegacyKeystoreDecryptor({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.memoriacards.app/legacy_keystore';
  static const String hasLegacyWebViewDataMethod = 'hasLegacyWebViewData';
  static const String decryptMethod = 'decrypt';

  final MethodChannel _channel;

  @override
  Future<bool> hasLegacyWebViewData() async {
    final bool? result = await _channel.invokeMethod<bool>(
      hasLegacyWebViewDataMethod,
    );
    return result ?? true;
  }

  @override
  Future<String> decrypt({
    required String dateKey,
    required String iv,
    required String data,
  }) async {
    final String? plain = await _channel.invokeMethod<String>(
      decryptMethod,
      <String, Object?>{'dateKey': dateKey, 'iv': iv, 'data': data},
    );
    if (plain == null) {
      throw const LegacyUnsupportedException('Keystore returned no content.');
    }
    return plain;
  }
}
