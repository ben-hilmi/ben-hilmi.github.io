import 'package:flutter/foundation.dart';

import '../core/error/global_error_handler.dart';
import '../data/datasources/preferences.dart';
import '../domain/repositories/ad_repository.dart';
import '../domain/repositories/iap_repository.dart';
import '../domain/repositories/journal_repository.dart';
import '../domain/repositories/security_repository.dart';
import '../domain/repositories/theme_repository.dart';
import '../domain/services/pdf_export_service.dart';

/// Uygulamanın değiştirilemez bağımlılık paketi.
///
/// `RepositoryProvider<dynamic>` listeleri yerine tek bir tipli sözleşme
/// kullanılır. Testler fake repository'leri doğrudan buraya koyar; production
/// [main.dart] gerçek implementasyonları enjekte eder.
@immutable
class AppDependencies {
  const AppDependencies({
    required this.journalRepository,
    required this.themeRepository,
    required this.preferences,
    required this.securityRepository,
    required this.adRepository,
    required this.iapRepository,
    required this.crashReporter,
    required this.language,
    this.pdfExport = const NoOpPdfExportService(),
  });

  final JournalRepository journalRepository;
  final ThemeRepository themeRepository;
  final PreferencesStore preferences;
  final SecurityRepository securityRepository;
  final AdRepository adRepository;
  final IapRepository iapRepository;
  final CrashReporter crashReporter;
  final String language;
  final PdfExportService pdfExport;
}
