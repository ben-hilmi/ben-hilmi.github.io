import 'dart:convert';

import '../../core/constants/app_constants.dart';
import '../../data/datasources/preferences.dart';

/// Vite `fullCardAdDiagnostics.js` birebir Dart portu.
///
/// Tanılama hiçbir zaman gezinmeyi engellemez; depolama hatası yutulur.
class FullCardAdDiagnostics {
  FullCardAdDiagnostics(this._prefs);

  final PreferencesStore _prefs;

  Future<Map<String, Object?>> read() async {
    try {
      final String? raw = await _prefs.read(
        AppConstants.prefFullCardAdDiagnostics,
      );
      if (raw == null || raw.isEmpty) return <String, Object?>{};
      final Object? value = jsonDecode(raw);
      if (value is! Map) return <String, Object?>{};
      return value.map(
        (Object? key, Object? value) =>
            MapEntry<String, Object?>('$key', value),
      );
    } on Object {
      return <String, Object?>{};
    }
  }

  Future<void> record(
    String event, {
    DateTime? at,
    Map<String, Object?>? details,
  }) async {
    try {
      final int time = (at ?? DateTime.now()).millisecondsSinceEpoch;
      final Map<String, Object?> diagnostics = await read();
      diagnostics[event] = time;
      if (details != null) {
        final Object? rawMeta = diagnostics['__meta'];
        final Map<String, Object?> meta = rawMeta is Map
            ? rawMeta.map(
                (Object? key, Object? value) =>
                    MapEntry<String, Object?>('$key', value),
              )
            : <String, Object?>{};
        meta[event] = details;
        diagnostics['__meta'] = meta;
      }
      await _prefs.write(
        AppConstants.prefFullCardAdDiagnostics,
        jsonEncode(diagnostics),
      );
      await _prefs.write(AppConstants.prefAdLastEvent, '$event:$time');
    } on Object {
      // Optional ad preference — asla günlüğü engellemez.
    }
  }

  Future<void> reportConfigError(
    String placement, {
    String? detail,
    DateTime? at,
  }) async {
    try {
      final Map<String, Object?> report = <String, Object?>{
        'placement': placement,
        'variable': placement == 'homeNative'
            ? 'VITE_ADMOB_HOME_NATIVE_ID'
            : 'VITE_ADMOB_NATIVE_ID',
        'detail': detail,
        'at': (at ?? DateTime.now()).toIso8601String(),
      };
      await _prefs.write(
        AppConstants.prefAdConfigError,
        jsonEncode(report),
      );
    } on Object {
      // Optional ad preference.
    }
  }

  Future<void> clear() async {
    try {
      await _prefs.write(AppConstants.prefFullCardAdDiagnostics, '{}');
      await _prefs.remove(AppConstants.prefAdLastEvent);
      await _prefs.remove(AppConstants.prefAdConfigError);
    } on Object {
      // Optional ad preference.
    }
  }
}
