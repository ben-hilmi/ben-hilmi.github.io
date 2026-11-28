import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute;

import '../constants/crypto_constants.dart';
import '../../data/models/backup_model.dart';
import 'backup_codec.dart';

/// v120 `utils/encryptedBackup.js` birebir Dart portu.
///
/// Zarf biçimi (AAB `index-C9dYWbyD.js` içinden doğrulandı):
/// ```json
/// {"format":"memoria-encrypted","version":1,"cipher":"AES-256-GCM",
///  "kdf":"PBKDF2-SHA256","iterations":600000,"salt":"...","iv":"...","data":"..."}
/// ```
/// `data`, `cipherText || 16 bayt MAC` birleşiminin base64'idir. AAD sabiti
/// `memoria-encrypted:v1:AES-256-GCM:PBKDF2-SHA256:600000` olup değiştirilemez.
abstract final class EncryptedBackup {
  static const String format = 'memoria-encrypted';
  static const int version = 1;
  static const String cipher = 'AES-256-GCM';
  static const String kdf = 'PBKDF2-SHA256';
  static const int iterations = 600000;
  static const int saltBytes = 16;
  static const int ivBytes = 12;
  static const int tagBytes = 16;
  static const String aad =
      'memoria-encrypted:v1:AES-256-GCM:PBKDF2-SHA256:600000';

  static const int _base64SaltLength = 24; // 16 bayt → 24 karakter
  static const int _base64IvLength = 16; // 12 bayt → 16 karakter

  /// Vite `MAX_PLAINTEXT_BYTES`: zarf boyutu düşülerek hesaplanır.
  static int get maxPlaintextBytes {
    final int envelope = jsonEncode(<String, dynamic>{
      'format': format,
      'version': version,
      'cipher': cipher,
      'kdf': kdf,
      'iterations': iterations,
      'salt': 'A' * _base64SaltLength,
      'iv': 'A' * _base64IvLength,
      'data': '',
    }).length;
    return ((CryptoConstants.maxBackupBytes - envelope) ~/ 4) * 3 - tagBytes;
  }

  /// Vite `decodedLength()` — base64 uzunluğundan çözülmüş bayt sayısı.
  static int decodedLength(String value) {
    if (value.isEmpty ||
        value.length > CryptoConstants.maxBackupBytes ||
        value.length % 4 != 0 ||
        !RegExp(r'^[A-Za-z0-9+/]*={0,2}$').hasMatch(value)) {
      throw const InvalidBackupException('Invalid base64.');
    }
    final int padding = value.endsWith('==')
        ? 2
        : (value.endsWith('=') ? 1 : 0);
    return value.length ~/ 4 * 3 - padding;
  }

  /// Vite `inspectBackup()` — şifreli/zarf alanlarını doğrular ve şifresiz
  /// yedekleri ayrıştırır. `decodeCiphertext: false` davranışı için
  /// [decodeCiphertext] = false kullanılır (salt/iv yerine yalnızca bayrak).
  static EncryptedInspection inspect(
    String content, {
    bool decodeCiphertext = true,
  }) {
    final int bytes = utf8.encode(content).length;
    if (bytes > CryptoConstants.maxBackupBytes) {
      throw const BackupTooLargeException();
    }
    final Object? parsed;
    try {
      parsed = jsonDecode(content);
    } on FormatException {
      throw const InvalidBackupException('Invalid JSON.');
    }
    if (parsed is! Map || parsed['format'] != format) {
      return EncryptedInspection(
        encrypted: false,
        model: BackupCodec.validateBackup(parsed),
      );
    }
    if (parsed['version'] != version ||
        parsed['cipher'] != cipher ||
        parsed['kdf'] != kdf ||
        parsed['iterations'] != iterations) {
      throw const InvalidBackupException('Invalid encrypted backup envelope.');
    }
    final String salt = parsed['salt'] as String? ?? '';
    final String iv = parsed['iv'] as String? ?? '';
    final String data = parsed['data'] as String? ?? '';
    final int saltLength = decodedLength(salt);
    final int ivLength = decodedLength(iv);
    final int dataLength = decodedLength(data);
    if (saltLength != saltBytes ||
        ivLength != ivBytes ||
        dataLength < tagBytes ||
        dataLength > CryptoConstants.maxBackupBytes) {
      throw const InvalidBackupException('Invalid encrypted backup fields.');
    }
    if (!decodeCiphertext) {
      return const EncryptedInspection(encrypted: true);
    }
    return EncryptedInspection(
      encrypted: true,
      salt: base64.decode(salt),
      iv: base64.decode(iv),
      ciphertext: base64.decode(data),
    );
  }

  /// Vite `encryptBackup()` — düz JSON yedeği parola ile şifreler.
  static Future<String> encrypt(
    String plainContent,
    String password, {
    int? iterationsForTest,
  }) async {
    if (password.length < 10 || password.length > 1024) {
      throw const InvalidBackupException('INVALID_PASSWORD');
    }
    final List<int> plain = utf8.encode(plainContent);
    if (plain.length > maxPlaintextBytes) {
      throw const BackupTooLargeException();
    }
    // Geçersiz bir yedek şifrelenmeden önce reddedilir (Vite `validate()`).
    BackupCodec.decode(plainContent, sizeLimit: maxPlaintextBytes);

    final Random random = Random.secure();
    final List<int> salt = List<int>.generate(
      saltBytes,
      (_) => random.nextInt(256),
      growable: false,
    );
    final List<int> iv = List<int>.generate(
      ivBytes,
      (_) => random.nextInt(256),
      growable: false,
    );
    final SecretKey key = await _derive(password, salt, iterationsForTest);
    final AesGcm algorithm = AesGcm.with256bits();
    final SecretBox box = await algorithm.encrypt(
      plain,
      secretKey: key,
      nonce: iv,
      aad: utf8.encode(aad),
    );
    final List<int> combined = <int>[...box.cipherText, ...box.mac.bytes];
    return jsonEncode(<String, dynamic>{
      'format': format,
      'version': version,
      'cipher': cipher,
      'kdf': kdf,
      'iterations': iterationsForTest ?? iterations,
      'salt': base64.encode(salt),
      'iv': base64.encode(iv),
      'data': base64.encode(combined),
    });
  }

  /// Vite `decryptBackupEntries()` — zarfı açar ve düz JSON metnini döner.
  /// Parola yanlışsa/veri bozuksa `WrongBackupPasswordException` fırlatılır.
  static Future<String> decrypt(
    String content,
    String password, {
    int? iterationsForTest,
  }) async {
    final EncryptedInspection inspected = inspect(content);
    if (!inspected.encrypted) return content;
    if (password.isEmpty || password.length > 1024) {
      throw const InvalidBackupException('INVALID_PASSWORD');
    }
    final SecretKey key = await _derive(
      password,
      inspected.salt!,
      iterationsForTest,
    );
    final List<int> combined = inspected.ciphertext!;
    final SecretBox box = SecretBox(
      combined.sublist(0, combined.length - tagBytes),
      nonce: inspected.iv!,
      mac: Mac(combined.sublist(combined.length - tagBytes)),
    );
    try {
      final List<int> plain = await AesGcm.with256bits().decrypt(
        box,
        secretKey: key,
        aad: utf8.encode(aad),
      );
      final String text = utf8.decode(plain, allowMalformed: false);
      // Vite `parseMemoriaBackup(text, stats)` eşdeğeri.
      BackupCodec.decode(text, sizeLimit: maxPlaintextBytes);
      return text;
    } on SecretBoxAuthenticationError {
      throw const WrongBackupPasswordException();
    } on FormatException {
      throw const WrongBackupPasswordException();
    }
  }

  static Future<SecretKey> _derive(
    String password,
    List<int> salt,
    int? iterationsForTest,
  ) async {
    // 600.000 iterasyon UI isolate'ini yüzlerce milisaniye bloklar; şifreli
    // yedek açma/kaydetme sırasında animasyonlar donar. Üretim türetmesini
    // arka plan isolate'ine alır, yalnızca 32 baytlık anahtarı geri taşırız.
    // Testlerde düşük iterasyon verildiğinde isolate kurulumu gereksizdir.
    if (iterationsForTest != null) {
      return Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: iterationsForTest,
        bits: 256,
      ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);
    }
    final List<int> bytes = await compute(
      _deriveBackupBytes,
      _BackupDeriveRequest(password, salt, iterations),
    );
    return SecretKey(bytes);
  }
}

class _BackupDeriveRequest {
  const _BackupDeriveRequest(this.password, this.salt, this.iterations);

  final String password;
  final List<int> salt;
  final int iterations;
}

/// [compute] geri çağrısı: yalnızca ilkel değerler isolate sınırından geçer.
Future<List<int>> _deriveBackupBytes(_BackupDeriveRequest request) async {
  final Pbkdf2 algorithm = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: request.iterations,
    bits: 256,
  );
  final SecretKey derived = await algorithm.deriveKey(
    secretKey: SecretKey(utf8.encode(request.password)),
    nonce: request.salt,
  );
  return await derived.extractBytes();
}

class EncryptedInspection {
  const EncryptedInspection({
    required this.encrypted,
    this.model,
    this.salt,
    this.iv,
    this.ciphertext,
  });

  final bool encrypted;
  final BackupModel? model;
  final List<int>? salt;
  final List<int>? iv;
  final List<int>? ciphertext;
}

class WrongBackupPasswordException implements Exception {
  const WrongBackupPasswordException();

  @override
  String toString() => 'WrongBackupPasswordException';
}
