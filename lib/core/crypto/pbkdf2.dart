import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute;

import '../constants/crypto_constants.dart';

/// v120 `pinSecurity.js` ile uyumlu PIN karma ve doğrulama.
///
/// PBKDF2-HMAC-SHA256, 210.000 iterasyon, 16 bayt salt, 256 bit çıktı.
/// Saklama biçimi: `pbkdf2:<base64(salt)>:<base64(hash)>`.
class PinHasher {
  PinHasher({Pbkdf2? algorithm})
    : _algorithm =
          algorithm ??
          Pbkdf2(
            macAlgorithm: Hmac.sha256(),
            iterations: CryptoConstants.pinIterations,
            bits: CryptoConstants.pinKeyBits,
          ),
      // Enjekte edilen algoritma testler için düşük iterasyonla gelir; o
      // yolda isolate kurulumu gereksizdir ve enjekte edilen ayar korunur.
      _useIsolate = algorithm == null;

  final Pbkdf2 _algorithm;
  final bool _useIsolate;

  Future<List<int>> _deriveBytes(String pin, List<int> salt) async {
    if (!_useIsolate) {
      final SecretKey derived = await _algorithm.deriveKey(
        secretKey: SecretKey(utf8.encode(pin)),
        nonce: salt,
      );
      return derived.extractBytes();
    }
    // 210.000 iterasyon kilit ekranında ana isolate'i bloklar; yalnızca
    // türetilen 32 bayt geri taşınır.
    return compute(
      _derivePinBytes,
      _PinDeriveRequest(pin, salt, CryptoConstants.pinIterations),
    );
  }

  Future<String> hash(String pin, {List<int>? salt}) async {
    final Random random = Random.secure();
    final List<int> usedSalt =
        salt ??
        List<int>.generate(
          CryptoConstants.pinSaltBytes,
          (int _) => random.nextInt(256),
          growable: false,
        );
    final List<int> bytes = await _deriveBytes(pin, usedSalt);
    return '${CryptoConstants.pinPrefix}:${base64.encode(usedSalt)}:${base64.encode(bytes)}';
  }

  Future<bool> verify(String pin, String stored) async {
    // Eski düz metin PIN: ilk başarılı açılışta PBKDF2 ile değiştirilir.
    // Düz metin olsa bile karşılaştırma sabit zamanlı yapılır; aksi hâlde
    // yanıt süresinden PIN karakterleri tek tek tahmin edilebilir.
    if (!stored.startsWith('${CryptoConstants.pinPrefix}:')) {
      return _constantTimeEquals(utf8.encode(pin), utf8.encode(stored));
    }
    final List<String> parts = stored.split(':');
    if (parts.length != 3) return false;
    try {
      final List<int> salt = base64.decode(parts[1]);
      final List<int> expected = base64.decode(parts[2]);
      final List<int> actual = await _deriveBytes(pin, salt);
      return _constantTimeEquals(actual, expected);
    } on FormatException {
      return false;
    }
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}

class _PinDeriveRequest {
  const _PinDeriveRequest(this.pin, this.salt, this.iterations);

  final String pin;
  final List<int> salt;
  final int iterations;
}

/// [compute] geri çağrısı: gizli PIN ve salt dışında hiçbir nesne taşınmaz.
Future<List<int>> _derivePinBytes(_PinDeriveRequest request) async {
  final Pbkdf2 algorithm = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: request.iterations,
    bits: CryptoConstants.pinKeyBits,
  );
  final SecretKey derived = await algorithm.deriveKey(
    secretKey: SecretKey(utf8.encode(request.pin)),
    nonce: request.salt,
  );
  return await derived.extractBytes();
}
