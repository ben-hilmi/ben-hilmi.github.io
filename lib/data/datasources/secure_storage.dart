import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/crypto/key_manager.dart';

/// Platform bağımlı güvenli depolama sözleşmesi.
abstract interface class SecureKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Android Keystore / iOS Keychain uygulaması.
class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  FlutterSecureKeyValueStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(resetOnError: false),
          );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Testlerde kullanılan bellek içi uygulama.
class InMemorySecureKeyValueStore implements SecureKeyValueStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}

/// [KeyStore] için güvenli depolama adaptörü.
class SecureStorageKeyStore implements KeyStore {
  SecureStorageKeyStore(this._store, {this.prefix = 'memoria_crypto_'});

  final SecureKeyValueStore _store;
  final String prefix;

  @override
  Future<List<int>?> read(String key) async {
    final String? encoded = await _store.read('$prefix$key');
    if (encoded == null) return null;
    try {
      return base64.decode(encoded);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(String key, List<int> value) =>
      _store.write('$prefix$key', base64.encode(value));

  @override
  Future<void> delete(String key) => _store.delete('$prefix$key');
}
