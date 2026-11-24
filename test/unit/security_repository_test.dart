import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/crypto_constants.dart';
import 'package:memoria_flutter/data/datasources/biometric.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/repositories/security_repository_impl.dart';

void main() {
  DateTime now = DateTime(2026, 11, 18, 12);
  late InMemoryPreferencesStore preferences;
  late InMemorySecureKeyValueStore secure;
  late FakeBiometricAuthenticator biometrics;
  late SecurityRepositoryImpl repository;

  setUp(() {
    now = DateTime(2026, 11, 18, 12);
    preferences = InMemoryPreferencesStore();
    secure = InMemorySecureKeyValueStore();
    biometrics = FakeBiometricAuthenticator();
    repository = SecurityRepositoryImpl(
      preferences: preferences,
      secure: secure,
      biometrics: biometrics,
      now: () => now,
    );
  });

  test('PIN ayarlanır, doğru PIN doğrulanır', () async {
    await repository.initialize();
    expect(await repository.hasPin(), isFalse);

    await repository.setPin('1234');
    expect(await repository.hasPin(), isTrue);
    expect(await repository.verifyPin('1234'), isTrue);
    expect(await repository.verifyPin('4321'), isFalse);

    final String? stored = await secure.read(CryptoConstants.pinHashStorageKey);
    expect(stored, startsWith('pbkdf2:'));
    expect(await preferences.read(CryptoConstants.pinHashStorageKey), isNull);
  });

  test('5 hatalı deneme 30 saniye kilitler', () async {
    await repository.setPin('1234');
    for (int i = 0; i < CryptoConstants.maxPinAttempts; i++) {
      expect(await repository.verifyPin('0000'), isFalse);
    }
    expect(await repository.isLockoutActive(), isTrue);
    expect((await repository.remainingLockout())!.inSeconds, 30);
    expect(await repository.verifyPin('1234'), isFalse);

    now = now.add(const Duration(seconds: 31));
    expect(await repository.isLockoutActive(), isFalse);
    expect(await repository.verifyPin('1234'), isTrue);
  });

  test(
    'eski düz metin PIN güvenli depoya taşınıp PBKDF2 ye yükseltilir',
    () async {
      await preferences.write(CryptoConstants.pinHashStorageKey, '1234');
      expect(await repository.verifyPin('1234'), isTrue);
      final String? stored = await secure.read(
        CryptoConstants.pinHashStorageKey,
      );
      expect(stored, startsWith('pbkdf2:'));
      expect(await preferences.read(CryptoConstants.pinHashStorageKey), isNull);
    },
  );

  test(
    'PIN modu yalnızca biyometri kabul eder, cihaz PIN ini reddeder',
    () async {
      await repository.setPin('1234');
      expect(
        await repository.authenticateBiometric(
          biometricOnly: true,
          localizedReason: 'Doğrula',
        ),
        isTrue,
      );
      expect(biometrics.lastBiometricOnly, isTrue);
      expect(
        await repository.authenticateBiometric(localizedReason: 'Doğrula'),
        isTrue,
      );
      expect(biometrics.lastBiometricOnly, isFalse);
    },
  );

  test('biyometri başarısızsa kilit açılmaz', () async {
    biometrics.succeeds = false;
    expect(await repository.authenticateBiometric(), isFalse);
    biometrics.succeeds = true;
    expect(await repository.authenticateBiometric(), isTrue);
  });

  test('arka plan kilidi süresi uygulanır', () async {
    await repository.setPin('1234');
    await repository.setLockTimeout(const Duration(minutes: 1));
    await repository.initialize();

    repository.markBackgrounded();
    expect(await repository.shouldLockOnResume(lockEnabled: true), isFalse);
    now = now.add(const Duration(minutes: 2));
    expect(await repository.shouldLockOnResume(lockEnabled: true), isTrue);
  });

  test('kilit kapalıyken arka plandan dönüş kilit açmaz', () async {
    await repository.initialize();
    repository.markBackgrounded();
    expect(await repository.shouldLockOnResume(lockEnabled: false), isFalse);
  });

  test('PIN olmadan device modu arka plandan dönüşte kilitlenir', () async {
    await repository.initialize();
    repository.markBackgrounded();
    expect(await repository.shouldLockOnResume(lockEnabled: true), isTrue);
  });

  test('PIN kaldırılınca kilit kayıtları temizlenir', () async {
    await repository.setPin('1234');
    await repository.clearPin();
    expect(await repository.hasPin(), isFalse);
    expect(await repository.remainingLockout(), isNull);
  });

  test('uzak geleceğe veya bozuk pinRetryAt değerine kilitlenmez', () async {
    await repository.setPin('1234');
    await secure.write(CryptoConstants.pinRetryAtKey, '9999999999999999');

    expect(await repository.remainingLockout(), isNull);
    expect(await secure.read(CryptoConstants.pinRetryAtKey), isNull);
    expect(await repository.verifyPin('1234'), isTrue);
  });
}
