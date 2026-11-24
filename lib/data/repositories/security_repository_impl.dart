import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/constants/crypto_constants.dart';
import 'package:memoria_flutter/core/crypto/pbkdf2.dart';
import 'package:memoria_flutter/data/datasources/biometric.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/domain/repositories/security_repository.dart';

/// PIN kullanılmayan akışlar (widget testleri) için güvenli no-op uygulama.
class NoOpSecurityRepository implements SecurityRepository {
  const NoOpSecurityRepository();

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasPin() async => false;

  @override
  Future<void> setPin(String pin) async {}

  @override
  Future<bool> verifyPin(String pin) async => false;

  @override
  Future<void> clearPin() async {}

  @override
  Future<bool> isBiometricAvailable() async => false;

  @override
  Future<bool> authenticateBiometric({
    bool biometricOnly = false,
    String? localizedReason,
  }) async => false;

  @override
  Future<bool> isLockoutActive() async => false;

  @override
  Future<Duration?> remainingLockout() async => null;

  @override
  Future<Duration> lockTimeout() async => Duration.zero;

  @override
  Future<void> setLockTimeout(Duration duration) async {}

  @override
  void markBackgrounded() {}

  @override
  Future<bool> shouldLockOnResume({required bool lockEnabled}) async => false;
}

/// v120 `pinSecurity.js` davranışı: PBKDF2 210.000, 5 hatalı denemede 30 sn kilit.
///
/// PIN hash'i, hata sayacı ve kilit zamanı artık [SecureKeyValueStore]
/// (Android Keystore / iOS Keychain) içinde tutulur. Eski sürümlerin
/// SharedPreferences kayıtları tek seferlik olarak taşınıp silinir; böylece
/// root/forensic erişiminde düz XML/plist'ten PIN hash'i okunamaz.
class SecurityRepositoryImpl implements SecurityRepository {
  SecurityRepositoryImpl({
    required this.preferences,
    required this.secure,
    required this.biometrics,
    PinHasher? hasher,
    DateTime Function()? now,
  }) : _hasher = hasher ?? PinHasher(),
       _now = now ?? DateTime.now;

  /// Yalnızca hassas olmayan tercihler (dil, kilit süresi) için kullanılır.
  final PreferencesStore preferences;

  /// PIN ile ilgili tüm hassas değerlerin kalıcı adresi.
  final SecureKeyValueStore secure;
  final BiometricAuthenticator biometrics;
  final PinHasher _hasher;
  final DateTime Function() _now;

  int _attempts = 0;
  Duration _lockTimeout = Duration.zero;
  DateTime? _backgroundedAt;

  /// Güvenli depoda yoksa eski düz metin kaydı okunur, güvenli depoya yazılır
  /// ve SharedPreferences kopyası silinir (tek seferlik geçiş).
  Future<String?> _read(String key) async {
    final String? value = await secure.read(key);
    if (value != null) return value;
    final String? legacy = await preferences.read(key);
    if (legacy == null) return null;
    await secure.write(key, legacy);
    await _removeLegacy(key);
    return legacy;
  }

  Future<void> _write(String key, String value) async {
    await secure.write(key, value);
    await _removeLegacy(key);
  }

  Future<void> _delete(String key) async {
    await secure.delete(key);
    await _removeLegacy(key);
  }

  Future<void> _removeLegacy(String key) async {
    if (await preferences.read(key) != null) {
      await preferences.remove(key);
    }
  }

  @override
  Future<void> initialize() async {
    // Tüm eski PIN kayıtlarını tek seferde güvenli depoya taşı.
    for (final String key in <String>[
      CryptoConstants.pinHashStorageKey,
      CryptoConstants.legacyPinStorageKey,
      CryptoConstants.pinFailuresKey,
      CryptoConstants.pinRetryAtKey,
    ]) {
      await _read(key);
    }
    final String? legacyAttempts = await _read(
      CryptoConstants.legacyPinFailuresKey,
    );
    String? attempts = await _read(CryptoConstants.pinFailuresKey);
    if (attempts == null && legacyAttempts != null) {
      // Eski Flutter sürümünden tek seferlik migrasyon (Vite anahtarı kazanır).
      await _write(CryptoConstants.pinFailuresKey, legacyAttempts);
      attempts = legacyAttempts;
    }
    _attempts = int.tryParse(attempts ?? '') ?? 0;
    final String? timeout = await preferences.read(
      AppConstants.prefLockTimeout,
    );
    _lockTimeout = _parseTimeout(timeout);
  }

  @override
  Future<bool> hasPin() async {
    final String? hash = await _read(CryptoConstants.pinHashStorageKey);
    return hash != null && hash.isNotEmpty;
  }

  @override
  Future<void> setPin(String pin) async {
    _validate(pin);
    await _write(CryptoConstants.pinHashStorageKey, await _hasher.hash(pin));
    await clearFailedAttempts();
  }

  @override
  Future<bool> verifyPin(String pin) async {
    if (await isLockoutActive()) return false;
    final String? stored = await _read(CryptoConstants.pinHashStorageKey);
    if (stored == null || stored.isEmpty) return false;

    final bool valid = await _hasher.verify(pin, stored);
    if (valid) {
      // Eski düz metin PIN ilk başarılı açılışta PBKDF2'ye yükseltilir.
      if (!stored.startsWith('${CryptoConstants.pinPrefix}:')) {
        await _write(
          CryptoConstants.pinHashStorageKey,
          await _hasher.hash(pin),
        );
      }
      await clearFailedAttempts();
      return true;
    }

    _attempts++;
    await _write(CryptoConstants.pinFailuresKey, '$_attempts');
    if (_attempts >= CryptoConstants.maxPinAttempts) {
      final DateTime until = _now().add(CryptoConstants.pinLockDuration);
      await _write(
        CryptoConstants.pinRetryAtKey,
        until.millisecondsSinceEpoch.toString(),
      );
      _attempts = 0;
      await _write(CryptoConstants.pinFailuresKey, '0');
    }
    return false;
  }

  @override
  Future<void> clearPin() async {
    await _delete(CryptoConstants.pinHashStorageKey);
    await _delete(CryptoConstants.legacyPinStorageKey);
    await clearFailedAttempts();
  }

  Future<void> clearFailedAttempts() async {
    _attempts = 0;
    await _delete(CryptoConstants.pinFailuresKey);
    await _delete(CryptoConstants.legacyPinFailuresKey);
    await _delete(CryptoConstants.pinRetryAtKey);
  }

  @override
  Future<bool> isBiometricAvailable() => biometrics.isAvailable();

  @override
  Future<bool> authenticateBiometric({
    bool biometricOnly = false,
    String? localizedReason,
  }) async {
    if (await isLockoutActive()) return false;
    final bool ok = await biometrics.authenticate(
      localizedReason: localizedReason ?? 'Memoria kilidini aç',
      biometricOnly: biometricOnly,
    );
    if (ok) await clearFailedAttempts();
    return ok;
  }

  @override
  Future<bool> isLockoutActive() => remainingLockout().then((d) => d != null);

  @override
  Future<Duration?> remainingLockout() async {
    final String? raw = await _read(CryptoConstants.pinRetryAtKey);
    if (raw == null) return null;
    final int? millis = int.tryParse(raw.trim());
    if (millis == null || millis <= 0) {
      await _delete(CryptoConstants.pinRetryAtKey);
      return null;
    }
    final DateTime now = _now();
    final int maxAllowedMillis = now
        .add(CryptoConstants.pinLockDuration)
        .millisecondsSinceEpoch;
    if (millis > maxAllowedMillis) {
      await _delete(CryptoConstants.pinRetryAtKey);
      return null;
    }
    final DateTime until = DateTime.fromMillisecondsSinceEpoch(millis);
    final Duration remaining = until.difference(now);
    if (remaining <= Duration.zero) {
      await _delete(CryptoConstants.pinRetryAtKey);
      return null;
    }
    return remaining;
  }

  @override
  Future<Duration> lockTimeout() async => _lockTimeout;

  @override
  Future<void> setLockTimeout(Duration duration) async {
    _lockTimeout = duration;
    await preferences.write(
      AppConstants.prefLockTimeout,
      duration.inMilliseconds.toString(),
    );
  }

  @override
  void markBackgrounded() => _backgroundedAt = _now();

  @override
  Future<bool> shouldLockOnResume({required bool lockEnabled}) async {
    // PIN yokken device modu geçerlidir; karar tamamen lockEnabled'a aittir.
    if (!lockEnabled) return false;
    final DateTime? backgrounded = _backgroundedAt;
    if (backgrounded == null) return true;
    return _now().difference(backgrounded) >= _lockTimeout;
  }

  static void _validate(String pin) {
    if (!RegExp(r'^\d{4,8}$').hasMatch(pin)) {
      // PIN değeri hata mesajına dahil edilmez; crash/log yollarına sızmasın.
      throw ArgumentError('PIN must be 4-8 digits');
    }
  }

  static Duration _parseTimeout(String? raw) {
    final int? millis = int.tryParse(raw ?? '');
    if (millis == null || millis < 0) return Duration.zero;
    return Duration(milliseconds: millis);
  }
}
