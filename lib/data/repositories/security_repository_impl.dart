import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/constants/crypto_constants.dart';
import 'package:memoria_flutter/core/crypto/pbkdf2.dart';
import 'package:memoria_flutter/data/datasources/biometric.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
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
  Future<bool> authenticateBiometric() async => false;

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
class SecurityRepositoryImpl implements SecurityRepository {
  SecurityRepositoryImpl({
    required this.preferences,
    required this.biometrics,
    PinHasher? hasher,
    DateTime Function()? now,
  }) : _hasher = hasher ?? PinHasher(),
       _now = now ?? DateTime.now;

  final PreferencesStore preferences;
  final BiometricAuthenticator biometrics;
  final PinHasher _hasher;
  final DateTime Function() _now;

  int _attempts = 0;
  Duration _lockTimeout = Duration.zero;
  DateTime? _backgroundedAt;

  @override
  Future<void> initialize() async {
    String? attempts = await preferences.read(CryptoConstants.pinFailuresKey);
    if (attempts == null) {
      // Eski Flutter sürümünden tek seferlik migrasyon (Vite anahtarı kazanır).
      attempts = await preferences.read(CryptoConstants.legacyPinFailuresKey);
      if (attempts != null) {
        await preferences.write(CryptoConstants.pinFailuresKey, attempts);
        await preferences.remove(CryptoConstants.legacyPinFailuresKey);
      }
    }
    _attempts = int.tryParse(attempts ?? '') ?? 0;
    final String? timeout = await preferences.read(
      AppConstants.prefLockTimeout,
    );
    _lockTimeout = _parseTimeout(timeout);
  }

  @override
  Future<bool> hasPin() async {
    final String? hash = await preferences.read(
      CryptoConstants.pinHashStorageKey,
    );
    return hash != null && hash.isNotEmpty;
  }

  @override
  Future<void> setPin(String pin) async {
    _validate(pin);
    await preferences.write(
      CryptoConstants.pinHashStorageKey,
      await _hasher.hash(pin),
    );
    await clearFailedAttempts();
  }

  @override
  Future<bool> verifyPin(String pin) async {
    if (await isLockoutActive()) return false;
    final String? stored = await preferences.read(
      CryptoConstants.pinHashStorageKey,
    );
    if (stored == null || stored.isEmpty) return false;

    final bool valid = await _hasher.verify(pin, stored);
    if (valid) {
      // Eski düz metin PIN ilk başarılı açılışta PBKDF2'ye yükseltilir.
      if (!stored.startsWith('${CryptoConstants.pinPrefix}:')) {
        await preferences.write(
          CryptoConstants.pinHashStorageKey,
          await _hasher.hash(pin),
        );
      }
      await clearFailedAttempts();
      return true;
    }

    _attempts++;
    await preferences.write(CryptoConstants.pinFailuresKey, '$_attempts');
    if (_attempts >= CryptoConstants.maxPinAttempts) {
      final DateTime until = _now().add(CryptoConstants.pinLockDuration);
      await preferences.write(
        CryptoConstants.pinRetryAtKey,
        until.millisecondsSinceEpoch.toString(),
      );
      _attempts = 0;
      await preferences.write(CryptoConstants.pinFailuresKey, '0');
    }
    return false;
  }

  @override
  Future<void> clearPin() async {
    await preferences.remove(CryptoConstants.pinHashStorageKey);
    await preferences.remove(CryptoConstants.legacyPinStorageKey);
    await clearFailedAttempts();
  }

  Future<void> clearFailedAttempts() async {
    _attempts = 0;
    await preferences.remove(CryptoConstants.pinFailuresKey);
    await preferences.remove(CryptoConstants.legacyPinFailuresKey);
    await preferences.remove(CryptoConstants.pinRetryAtKey);
  }

  @override
  Future<bool> isBiometricAvailable() => biometrics.isAvailable();

  @override
  Future<bool> authenticateBiometric() async {
    if (await isLockoutActive()) return false;
    final bool ok = await biometrics.authenticate(
      localizedReason: 'Memoria kilidini aç',
    );
    if (ok) await clearFailedAttempts();
    return ok;
  }

  @override
  Future<bool> isLockoutActive() => remainingLockout().then((d) => d != null);

  @override
  Future<Duration?> remainingLockout() async {
    final String? raw = await preferences.read(CryptoConstants.pinRetryAtKey);
    if (raw == null) return null;
    final int? millis = int.tryParse(raw);
    if (millis == null) return null;
    final DateTime until = DateTime.fromMillisecondsSinceEpoch(millis);
    final Duration remaining = until.difference(_now());
    if (remaining <= Duration.zero) {
      await preferences.remove(CryptoConstants.pinRetryAtKey);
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
      throw ArgumentError.value(pin, 'pin', 'PIN must be 4-8 digits');
    }
  }

  static Duration _parseTimeout(String? raw) {
    final int? millis = int.tryParse(raw ?? '');
    if (millis == null || millis < 0) return Duration.zero;
    return Duration(milliseconds: millis);
  }
}
