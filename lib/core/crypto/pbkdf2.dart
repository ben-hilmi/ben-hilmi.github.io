import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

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
          );

  final Pbkdf2 _algorithm;

  Future<String> hash(String pin, {List<int>? salt}) async {
    final Random random = Random.secure();
    final List<int> usedSalt =
        salt ??
        List<int>.generate(
          CryptoConstants.pinSaltBytes,
          (int _) => random.nextInt(256),
          growable: false,
        );
    final SecretKey derived = await _algorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(pin)),
      nonce: usedSalt,
    );
    final List<int> bytes = await derived.extractBytes();
    return '${CryptoConstants.pinPrefix}:${base64.encode(usedSalt)}:${base64.encode(bytes)}';
  }

  Future<bool> verify(String pin, String stored) async {
    // Eski düz metin PIN: ilk başarılı açılışta PBKDF2 ile değiştirilir.
    if (!stored.startsWith('${CryptoConstants.pinPrefix}:')) {
      return pin == stored;
    }
    final List<String> parts = stored.split(':');
    if (parts.length != 3) return false;
    try {
      final List<int> salt = base64.decode(parts[1]);
      final List<int> expected = base64.decode(parts[2]);
      final SecretKey derived = await _algorithm.deriveKey(
        secretKey: SecretKey(utf8.encode(pin)),
        nonce: salt,
      );
      final List<int> actual = await derived.extractBytes();
      return _constantTimeEquals(actual, expected);
    } on FormatException {
      return false;
    }
  }

  /// Salt'ı saklanan değerden çıkarır (migrasyon / yeniden karma için).
  List<int>? saltOf(String stored) {
    if (!stored.startsWith('${CryptoConstants.pinPrefix}:')) return null;
    final List<String> parts = stored.split(':');
    if (parts.length != 3) return null;
    try {
      return base64.decode(parts[1]);
    } on FormatException {
      return null;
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
