import 'dart:math';

import '../constants/crypto_constants.dart';

/// Anahtar deposu soyutlaması. Flutter tarafında `flutter_secure_storage`,
/// testlerde bellek içi uygulama kullanılır.
abstract interface class KeyStore {
  Future<List<int>?> read(String key);
  Future<void> write(String key, List<int> value);
  Future<void> delete(String key);
}

/// Testler ve izole edilmiş akışlar için anahtar deposu.
class InMemoryKeyStore implements KeyStore {
  final Map<String, List<int>> _values = <String, List<int>>{};

  @override
  Future<List<int>?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, List<int> value) async {
    _values[key] = List<int>.from(value);
  }

  @override
  Future<void> delete(String key) async => _values.remove(key);
}

/// Günlük AES anahtarının yaşam döngüsü.
class KeyManager {
  KeyManager(this._store, {this.keyName = 'memoria_day_key_v2'});

  final KeyStore _store;
  final String keyName;
  Future<List<int>>? _creating;

  Future<List<int>> getOrCreateDayKey() {
    final Future<List<int>>? pending = _creating;
    if (pending != null) return pending;
    final Future<List<int>> creating = _getOrCreate();
    _creating = creating;
    creating.then<void>(
      (_) {
        _creating = null;
      },
      onError: (Object _, StackTrace _) {
        _creating = null;
      },
    );
    return creating;
  }

  Future<List<int>> _getOrCreate() async {
    final List<int>? existing = await _store.read(keyName);
    if (existing != null && existing.length == CryptoConstants.aesKeyBytes) {
      return existing;
    }
    if (existing != null) throw StateError('DAY_KEY_INVALID');
    final Random random = Random.secure();
    final List<int> created = List<int>.generate(
      CryptoConstants.aesKeyBytes,
      (int _) => random.nextInt(256),
      growable: false,
    );
    await _store.write(keyName, created);
    final List<int>? persisted = await _store.read(keyName);
    if (persisted == null || persisted.length != created.length) {
      throw StateError('DAY_KEY_WRITE_FAILED');
    }
    int difference = 0;
    for (int i = 0; i < created.length; i++) {
      difference |= persisted[i] ^ created[i];
    }
    if (difference != 0) throw StateError('DAY_KEY_WRITE_FAILED');
    return created;
  }

  /// Ham anahtarı okur; bozuk/eksik değerleri `null` olarak döndürür.
  Future<List<int>?> readDayKey() => _store.read(keyName);

  /// Yalnızca AES-256 uzunluğundaki anahtarı döndürür.
  ///
  /// Şifreli günler varken bu değer `null` ise yumuşak bir şekilde yeni anahtar
  /// üretilmemelidir; çağıran taraf bunu hata olarak ele alır.
  Future<List<int>?> readValidDayKey() async {
    final List<int>? raw = await readDayKey();
    if (raw == null || raw.length != CryptoConstants.aesKeyBytes) return null;
    return List<int>.from(raw, growable: false);
  }

  Future<void> clear() => _store.delete(keyName);
}

