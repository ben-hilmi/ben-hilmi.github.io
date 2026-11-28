import 'package:flutter/foundation.dart' show kDebugMode;

/// Hata günlükçüsü.
///
/// GÜVENLİK: `error.toString()` asla yazılmaz; yalnızca hata tipi, seviye ve
/// etiket tutulur. Yığın izi yalnızca debug derlemelerinde basılır ve veri
/// URI'si / uzun base64 / mutlak dosya yolu gibi hassas parçalar süzülür.
/// Son kayıtlar bellek içinde sınırlı bir halkada tutulur; çöküş raporuna
/// eklenerek destek ekiplerine bağlam sağlar.
abstract final class AppLogger {
  static const int _maxEntries = 32;
  static const int _maxStackLength = 1200;

  static final RegExp _dataUriPattern = RegExp(
    r'data:[^\s]+',
    caseSensitive: false,
  );
  static final RegExp _longBase64Pattern = RegExp(r'[A-Za-z0-9+/]{40,}={0,2}');
  static final RegExp _absolutePathPattern = RegExp(
    r'(?:[A-Za-z]:\\|/(?:Users|home|tmp|build|src)/)[^\s,)]+',
    caseSensitive: false,
  );

  static final List<String> _history = <String>[];

  /// Son [_maxEntries] tanılama kaydı (en eskiden en yeniye).
  static List<String> get recentEntries => List<String>.unmodifiable(_history);

  /// Testler arası durum sızıntısını önler.
  static void clear() => _history.clear();

  static void warn(String tag, Object error, [StackTrace? stack]) =>
      _log('WARN', tag, error, stack);

  static void error(String tag, Object error, [StackTrace? stack]) =>
      _log('ERROR', tag, error, stack);

  static void _log(String level, String tag, Object error, StackTrace? stack) {
    final String entry =
        '${DateTime.now().toIso8601String()} $level [memoria:$tag] '
        '${error.runtimeType}';
    _history.add(entry);
    if (_history.length > _maxEntries) {
      _history.removeAt(0);
    }
    if (!kDebugMode) return;
    // ignore: avoid_print
    print(entry);
    if (stack != null) {
      // ignore: avoid_print
      print(_sanitizeStack(stack.toString()));
    }
  }

  static String _sanitizeStack(String value) {
    String sanitized = value.replaceAll(_dataUriPattern, '[redacted]');
    sanitized = sanitized.replaceAll(_longBase64Pattern, '[redacted]');
    sanitized = sanitized.replaceAll(_absolutePathPattern, '[path]');
    if (sanitized.length > _maxStackLength) {
      sanitized = '${sanitized.substring(0, _maxStackLength)}\n… [truncated]';
    }
    return sanitized;
  }
}
