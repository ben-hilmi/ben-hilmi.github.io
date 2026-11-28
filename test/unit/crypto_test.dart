import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/crypto_constants.dart';
import 'package:memoria_flutter/core/crypto/aes_gcm.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/crypto/legacy_xor.dart';
import 'package:memoria_flutter/core/crypto/pbkdf2.dart';

/// Bu vektörler tools/generate_v120_vectors.mjs ile, v120'nin kullandığı
/// WebCrypto API'sinden üretildi. Dart çıktısı bunlarla birebir eşleşmeli.
void main() {
  const String expectedPinHash =
      'pbkdf2:AAECAwQFBgcICQoLDA0ODw==:lC7thYbwSqjMSxRTfrArtgG2cXSbb5XAei0iYfg+dac=';
  const String dateKey = '2026-11-18';
  const String plainText = '[{"id":"a","time":"12:34","text":"merhaba"}]';
  const String expectedIv = 'AAECAwQFBgcICQoL';
  const String expectedData =
      'HHn0cqHH+DnsY7upxYAVCKHspQXCQWxIGkvH8XgRdJA7MsOZ3alz+hWGArD3tTsD4OH0jX4SS/HM+BNd';
  const String expectedXor = 'C6zfDwCc2AJBHBYr';

  final List<int> salt = List<int>.generate(16, (int i) => i);
  final List<int> aesKey = List<int>.generate(32, (int i) => i);
  final List<int> nonce = List<int>.generate(12, (int i) => i);

  group('PIN — v120 uyumluluğu', () {
    test('PBKDF2 210000 iterasyon, WebCrypto vektörüyle aynı', () async {
      expect(CryptoConstants.pinIterations, 210000);
      final String hash = await PinHasher().hash('1234', salt: salt);
      expect(hash, expectedPinHash);
    });

    test('doğru PIN doğrulanıyor, yanlış PIN reddediliyor', () async {
      final PinHasher hasher = PinHasher();
      expect(await hasher.verify('1234', expectedPinHash), isTrue);
      expect(await hasher.verify('4321', expectedPinHash), isFalse);
    });

    test('eski düz metin PIN yedeği çalışıyor', () async {
      expect(await PinHasher().verify('eski-pin', 'eski-pin'), isTrue);
      expect(await PinHasher().verify('yanlis', 'eski-pin'), isFalse);
      // Aynı uzunlukta farklı PIN de reddedilir (sabit zamanlı karşılaştırma).
      expect(await PinHasher().verify('eski-pjn', 'eski-pin'), isFalse);
    });

    test('bozuk saklanan değer güvenle reddediliyor', () async {
      expect(await PinHasher().verify('1234', 'pbkdf2:!!:??'), isFalse);
      expect(await PinHasher().verify('1234', 'pbkdf2:AAECAwQ='), isFalse);
    });
  });

  group('AES-GCM — AAD = dateKey', () {
    test('AAD tarih stringidir, sabit değildir', () {
      expect(
        String.fromCharCodes(CryptoConstants.aadForDateKey(dateKey)),
        dateKey,
      );
    });

    test('WebCrypto vektörüyle birebir şifreli çıktı', () async {
      final SealedDay sealed = await DayCipher().seal(
        dateKey: dateKey,
        plainText: plainText,
        key: aesKey,
        nonce: nonce,
      );
      expect(sealed.version, 2);
      expect(sealed.iv, expectedIv);
      expect(sealed.data, expectedData);
    });

    test('v120 kaydı açılıyor', () async {
      final String opened = await DayCipher().open(
        dateKey: dateKey,
        sealed: const SealedDay(
          provider: 'web',
          iv: expectedIv,
          data: expectedData,
        ),
        key: aesKey,
      );
      expect(opened, plainText);
    });

    test('yanlış tarih (AAD) authentication hatası veriyor', () async {
      await expectLater(
        DayCipher().open(
          dateKey: '2026-11-19',
          sealed: const SealedDay(
            provider: 'web',
            iv: expectedIv,
            data: expectedData,
          ),
          key: aesKey,
        ),
        throwsA(anything),
      );
    });

    test(
      'bozuk IV uzunluğu FormatException verir (ArgumentError değil)',
      () async {
        await expectLater(
          DayCipher().open(
            dateKey: dateKey,
            sealed: SealedDay(
              provider: 'web',
              iv: base64.encode(<int>[1, 2, 3]),
              data: expectedData,
            ),
            key: aesKey,
          ),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test('seal geçersiz nonce uzunluğunu reddeder', () async {
      await expectLater(
        DayCipher().seal(
          dateKey: dateKey,
          plainText: plainText,
          key: aesKey,
          nonce: <int>[1, 2, 3],
        ),
        throwsArgumentError,
      );
    });
  });

  group('Eski XOR katmanı', () {
    test('sabit anahtarla WebCrypto vektörüyle aynı', () {
      expect(CryptoConstants.legacyXorKey, 'local_diary_user');
      expect(LegacyXor.encrypt('günlük not'), expectedXor);
      expect(LegacyXor.decrypt(expectedXor), 'günlük not');
    });
  });

  group('KeyManager', () {
    test('anahtar bir kez üretilip korunuyor', () async {
      final KeyManager manager = KeyManager(InMemoryKeyStore());
      final List<int> first = await manager.getOrCreateDayKey();
      final List<int> second = await manager.getOrCreateDayKey();
      expect(first.length, 32);
      expect(second, first);
    });

    test('32 bayt olmayan anahtar geçersiz sayılır', () async {
      final InMemoryKeyStore store = InMemoryKeyStore();
      final KeyManager manager = KeyManager(store);
      await store.write(manager.keyName, <int>[1, 2, 3]);
      expect(await manager.readValidDayKey(), isNull);
      await expectLater(manager.getOrCreateDayKey(), throwsStateError);
      expect(await store.read(manager.keyName), <int>[1, 2, 3]);
    });
  });
}
