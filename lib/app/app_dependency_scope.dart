import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/i18n/app_strings.dart';
import '../data/datasources/preferences.dart';
import '../domain/repositories/ad_repository.dart';
import '../domain/repositories/iap_repository.dart';
import '../domain/repositories/journal_repository.dart';
import '../domain/repositories/security_repository.dart';
import '../domain/repositories/theme_repository.dart';
import '../domain/services/pdf_export_service.dart';
import 'app_dependencies.dart';

/// [AppDependencies] paketini tip güvenli `RepositoryProvider` katmanlarına
/// dönüştürür. `MultiRepositoryProvider<dynamic>` yerine iç içe tipli
/// provider'lar kullanılır; yanlış tip enjeksiyonu derleme zamanında yakalanır.
class AppDependencyScope extends StatelessWidget {
  const AppDependencyScope({
    super.key,
    required this.dependencies,
    required this.child,
  });

  final AppDependencies dependencies;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<JournalRepository>.value(
      value: dependencies.journalRepository,
      child: RepositoryProvider<ThemeRepository>.value(
        value: dependencies.themeRepository,
        child: RepositoryProvider<PreferencesStore>.value(
          value: dependencies.preferences,
          child: RepositoryProvider<SecurityRepository>.value(
            value: dependencies.securityRepository,
            child: RepositoryProvider<AdRepository>.value(
              value: dependencies.adRepository,
              child: RepositoryProvider<IapRepository>.value(
                value: dependencies.iapRepository,
                child: RepositoryProvider<AppStrings>.value(
                  value: AppStrings(dependencies.language),
                  child: RepositoryProvider<PdfExportService>.value(
                    value: dependencies.pdfExport,
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
