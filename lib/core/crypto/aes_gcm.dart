import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../constants/crypto_constants.dart';

/// v120 `encrypted_days_v2` kaydı: `{version:2, provider, iv, data}`.
///
/// `iv` ve `data` base64'dir. WebCrypto uyumluluğu için `data`,
/// `cipherText || 16 bayt MAC` birleşimini içerir.
class SealedDay {
  final int version;
  final String provider;
  final String iv;
  final String data;

  const SealedDay({
    this.version = CryptoConstants.dayVersion,
    required this.provider,
    required this.iv,
    required this.data,
  });

  factory SealedDay.fromJson(Map<String, dynamic> json) {
    return SealedDay(
      version: (json['version'] as num?)?.toInt() ?? CryptoConstants.dayVersion,
      provider: (json['provider'] as String?) ?? '',
      iv: (json['iv'] as String?) ?? '',
      data: (json['data'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': version,
    'provider': provider,
    'iv': iv,
    'data': data,
  };
}

/// Gün bazlı AES-256-GCM şifreleme.
///
/// KRİTİK: AAD = `UTF8(dateKey)`, yani o günün tarihi. PRD v2'deki sabit
/// `memoria-encrypted:v1:...` değeri kullanılmaz; kullanırsa v120 verisi
/// açılamaz (authentication tag hatası).
class DayCipher {
  DayCipher({AesGcm? algorithm})
    : _algorithm = algorithm ?? AesGcm.with256bits();

  final AesGcm _algorithm;

  Future<SealedDay> seal({
    required String dateKey,
    required String plainText,
    required List<int> key,
    String provider = CryptoConstants.webProvider,
    List<int>? nonce,
  }) async {
    final List<int> usedNonce = nonce ?? _algorithm.newNonce();
    if (usedNonce.length != CryptoConstants.aesNonceBytes) {
      // GCM nonce tekrarı / yanlış uzunluk katastropiktir. Üretim çağrıları
      // _algorithm.newNonce() kullanır; bu kontrol yalnızca API kötüye
      // kullanımını erken yakalar.
      throw ArgumentError('AES-GCM nonce must be 12 bytes.');
    }
    final SecretBox box = await _algorithm.encrypt(
      utf8.encode(plainText),
      secretKey: SecretKey(key),
      nonce: usedNonce,
      aad: CryptoConstants.aadForDateKey(dateKey),
    );
    final List<int> combined = <int>[...box.cipherText, ...box.mac.bytes];
    return SealedDay(
      version: CryptoConstants.dayVersion,
      provider: provider,
      iv: base64.encode(usedNonce),
      data: base64.encode(combined),
    );
  }

  Future<String> open({
    required String dateKey,
    required SealedDay sealed,
    required List<int> key,
  }) async {
    if (sealed.version != CryptoConstants.dayVersion) {
      throw UnsupportedError(
        'Unsupported sealed day version: ${sealed.version}',
      );
    }
    final List<int> combined = base64.decode(sealed.data);
    const int tagLength = 16;
    if (combined.length < tagLength) {
      throw const FormatException('Sealed day payload is too short.');
    }
    final List<int> nonce = base64.decode(sealed.iv);
    // cryptography paketi hatalı nonce uzunluğunda ArgumentError (bir Error)
    // fırlatır. Bu, repository'lerin `on Exception` korumasını deler ve tek
    // bozuk satırın tüm günlüğü okunamaz hale getirir. FormatException'a
    // çevirerek bozuk kaydın atlanmasını sağlarız.
    if (nonce.length != CryptoConstants.aesNonceBytes) {
      throw const FormatException('Sealed day IV has invalid length.');
    }
    final SecretBox box = SecretBox(
      combined.sublist(0, combined.length - tagLength),
      nonce: nonce,
      mac: Mac(combined.sublist(combined.length - tagLength)),
    );
    final List<int> plain = await _algorithm.decrypt(
      box,
      secretKey: SecretKey(key),
      aad: CryptoConstants.aadForDateKey(dateKey),
    );
    return utf8.decode(plain);
  }
}
