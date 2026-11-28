import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'app_logger.dart';

/// Hata mesajında not içeriği / veri URI'si ya da uzun base64 blogu
/// görünmesin: kopyalanabilir rapor yalnızca tanılama amaçlıdır.
const int _maxMessageLength = 300;
const int _maxStackLength = 2000;

final RegExp _dataUriPattern = RegExp(r'data:[^\s]+', caseSensitive: false);
final RegExp _longBase64Pattern = RegExp(r'[A-Za-z0-9+/]{40,}={0,2}');
final RegExp _newlinePattern = RegExp(r'[\r\n]+');

String _sanitizeMessage(String value) {
  String sanitized = value.replaceAll(_dataUriPattern, '[redacted]');
  sanitized = sanitized.replaceAll(_longBase64Pattern, '[redacted]');
  sanitized = sanitized.replaceAll(_newlinePattern, ' ');
  if (sanitized.length > _maxMessageLength) {
    sanitized = '${sanitized.substring(0, _maxMessageLength)}…';
  }
  return sanitized;
}

String _sanitizeStack(String value) {
  if (value.length <= _maxStackLength) return value;
  return '${value.substring(0, _maxStackLength)}\n… [truncated]';
}

/// Kullanıcıya gösterilmek üzere normalize edilmiş hata raporu.
class CrashReport {
  const CrashReport({
    required this.message,
    required this.stack,
    required this.timestamp,
  });

  factory CrashReport.from(FlutterErrorDetails details) => CrashReport(
    message: _sanitizeMessage(details.exception.toString()),
    stack: _sanitizeStack(details.stack?.toString() ?? ''),
    timestamp: DateTime.now(),
  );

  factory CrashReport.fromError(Object error, StackTrace? stack) => CrashReport(
    message: _sanitizeMessage(error.toString()),
    stack: _sanitizeStack(stack?.toString() ?? ''),
    timestamp: DateTime.now(),
  );

  final String message;
  final String stack;
  final DateTime timestamp;

  /// "Hata Detayını Kopyala" içeriği — PIN/anahtar/not içermez.
  String get detailsText {
    final String recent = AppLogger.recentEntries.isEmpty
        ? ''
        : '\n\nSon tanılama olayları:\n${AppLogger.recentEntries.join('\n')}';
    return 'Memoria — ${timestamp.toIso8601String()}\n\n'
        '${_sanitizeMessage(message)}\n\n${_sanitizeStack(stack)}$recent';
  }
}

/// Global hata durumu. [MemoriaApp] bu notifier'ı izleyip çöküş ekranını açar.
class CrashReporter {
  CrashReporter({this.language = 'tr'});

  static final CrashReporter instance = CrashReporter();

  final ValueNotifier<CrashReport?> current = ValueNotifier<CrashReport?>(null);

  /// Dil değişince `ErrorWidget.builder` da doğru dilde metin üretsin.
  String language;

  bool get hasCrash => current.value != null;

  void reportFlutterError(FlutterErrorDetails details) {
    current.value = CrashReport.from(details);
  }

  void reportError(Object error, StackTrace? stack) {
    current.value = CrashReport.fromError(error, stack);
  }

  void clear() => current.value = null;

  void dispose() => current.dispose();
}

/// `FlutterError.onError`, `PlatformDispatcher.onError` ve `ErrorWidget.builder`
/// kurulumu. Çöküş ekranı widget'ı enjeksiyonla verilir; `core` katmanı
/// `presentation`'a bağımlı olmaz.
CrashReporter installGlobalErrorHandler({
  CrashReporter? reporter,
  required Widget Function(CrashReport report, CrashReporter reporter)
  buildCrashScreen,
}) {
  final CrashReporter active = reporter ?? CrashReporter.instance;

  FlutterError.onError = (FlutterErrorDetails details) {
    active.reportFlutterError(details);
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    active.reportError(error, stack);
    return true;
  };

  ErrorWidget.builder = (FlutterErrorDetails details) => Directionality(
    textDirection: TextDirection.ltr,
    child: buildCrashScreen(CrashReport.from(details), active),
  );

  return active;
}
