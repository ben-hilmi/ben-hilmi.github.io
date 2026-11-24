import '../../../core/error/app_logger.dart';

const String adRepositoryTag = 'AdRepository';

/// Yalnızca hata sınıfını loglar; reklam ID'leri asla yazılmaz.
void logAdWarning(Object error, [StackTrace? stack]) =>
    AppLogger.warn(adRepositoryTag, error, stack);
