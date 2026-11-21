import 'dart:convert';

import '../constants/crypto_constants.dart';

// Read-only legacy migration compatibility; never used for new journal writes.

/// v120'den önceki `diary_local_entries` katmanı: XOR + base64.
/// Anahtar sabittir: `local_diary_user` (`cryptoUtils.js`).
class LegacyXor {
  const LegacyXor._();

  static String encrypt(
    String plain, {
    String key = CryptoConstants.legacyXorKey,
  }) {
    return base64.encode(_transform(utf8.encode(plain), key));
  }

  static String decrypt(
    String cipher, {
    String key = CryptoConstants.legacyXorKey,
  }) {
    return utf8.decode(_transform(base64.decode(cipher), key));
  }

  static List<int> _transform(List<int> input, String key) {
    final List<int> keyBytes = utf8.encode(key);
    return List<int>.generate(
      input.length,
      (int i) => input[i] ^ keyBytes[i % keyBytes.length],
      growable: false,
    );
  }
}
