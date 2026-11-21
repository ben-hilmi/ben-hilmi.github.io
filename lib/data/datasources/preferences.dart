import 'package:shared_preferences/shared_preferences.dart';

/// Migrasyon bayrağı ve basit tercihler için depolama sözleşmesi.
abstract interface class PreferencesStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

class InMemoryPreferencesStore implements PreferencesStore {
  InMemoryPreferencesStore([Map<String, String>? initial])
    : _values = <String, String>{...?initial};

  final Map<String, String> _values;

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> remove(String key) async => _values.remove(key);
}

class SharedPreferencesStore implements PreferencesStore {
  SharedPreferencesStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<SharedPreferencesStore> create() async =>
      SharedPreferencesStore(await SharedPreferences.getInstance());

  @override
  Future<String?> read(String key) async => _prefs.getString(key);

  @override
  Future<void> write(String key, String value) async {
    if (!await _prefs.setString(key, value)) {
      throw StateError('PREFERENCE_WRITE_FAILED');
    }
  }

  @override
  Future<void> remove(String key) async {
    if (!await _prefs.remove(key)) throw StateError('PREFERENCE_REMOVE_FAILED');
  }
}
