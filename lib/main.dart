import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';

import 'app.dart';
import 'app/app_dependencies.dart';
import 'core/constants/ad_constants.dart';
import 'core/constants/app_constants.dart';
import 'core/constants/theme_tokens.dart';
import 'core/crypto/key_manager.dart';
import 'core/error/global_error_handler.dart';
import 'core/error/safe_mode.dart';
import 'core/utils/memoria_feedback.dart';
import 'data/datasources/biometric.dart';
import 'data/datasources/local_database.dart';
import 'data/datasources/preferences.dart';
import 'data/datasources/secure_storage.dart';
import 'data/repositories/ad_repository_impl.dart';
import 'data/repositories/iap_repository_impl.dart';
import 'data/repositories/journal_repository_impl.dart';
import 'data/repositories/security_repository_impl.dart';
import 'data/repositories/theme_repository_impl.dart';
import 'data/migration/legacy_bridge.dart';
import 'domain/services/ad_timing.dart';
import 'domain/services/pdf_export_service.dart';
import 'presentation/screens/crash_screen.dart';
import 'presentation/screens/legacy_migration_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final PreferencesStore preferences = await SharedPreferencesStore.create();

  // Dokunsal geri bildirim tercihi uygulama genelinde tek kapıdan okunur.
  // Ayarlar ekranı bu alanı canlı olarak günceller.
  MemoriaFeedback.enabled =
      await preferences.read(AppConstants.prefHapticsEnabled) != '0';

  final SecureKeyValueStore secure = FlutterSecureKeyValueStore();
  final LocalDatabase database = LocalDatabase();
  final KeyManager keyManager = KeyManager(SecureStorageKeyStore(secure));

  final JournalRepositoryImpl journal = JournalRepositoryImpl(
    dayStore: database,
    keyManager: keyManager,
  );
  final ThemeRepositoryImpl theme = ThemeRepositoryImpl(
    preferences: preferences,
    rewards: secure,
  );
  final SecurityRepositoryImpl security = SecurityRepositoryImpl(
    preferences: preferences,
    biometrics: LocalAuthBiometricAuthenticator(),
  );
  final AdMobAdRepository ads = AdMobAdRepository();
  final StoreIapRepository iap = StoreIapRepository(preferences: preferences);

  await theme.initialize();
  final StreamSubscription<Set<String>> iapSubscription =
      iap.purchased.listen((Set<String> skus) {
    theme.setPurchasedThemeIds(<String>{
      for (final String sku in skus)
        if (AdConstants.themeIdForSku(sku) != null)
          AdConstants.themeIdForSku(sku)!,
    });
  });

  final String language =
      await preferences.read(AppConstants.prefLanguage) ?? 'tr';

  // PRD v3 §14 — global hata yakalama ve 6 dilde çöküş ekranı.
  final CrashReporter reporter = installGlobalErrorHandler(
    buildCrashScreen: (CrashReport report, CrashReporter reporter) =>
        MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppThemes.midnight.toThemeData(),
      home: CrashScreen(
        report: report,
        language: reporter.language,
        onSafeMode: () async {
          await SafeModeService(preferences).reset(
            afterReset: () => theme.select(AppConstants.defaultThemeId),
          );
          reporter.clear();
        },
      ),
    ),
  );
  reporter.language = language;

  final AppDependencies dependencies = AppDependencies(
    journalRepository: journal,
    themeRepository: theme,
    preferences: preferences,
    securityRepository: security,
    adRepository: ads,
    iapRepository: iap,
    crashReporter: reporter,
    language: language,
    pdfExport: PrintingPdfExportService(),
  );

  void startApp() {
    runApp(MemoriaApp.fromDependencies(
      dependencies,
      onDispose: () => unawaited(iapSubscription.cancel()),
    ));
  }

  // PRD v3 §8 — eski Capacitor IndexedDB verisi yalnızca Android'de ve
  // yalnızca bir kez aktarılır. Ekran, WebView export'unu mevcut
  // LegacyMigrationService/LegacyRegistry akışına besler. Hata durumunda
  // bayrak yazılmaz; eski veri korunur ve yedek içe aktarma yolu sunulur.
  final bool migrationNeeded =
      await preferences.read(AppConstants.prefMigratedV3) != 'true';

  if (defaultTargetPlatform == TargetPlatform.android && migrationNeeded) {
    runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppThemes.midnight.toThemeData(),
      home: LegacyMigrationScreen(
        preferences: preferences,
        dayStore: database,
        keyManager: keyManager,
        decryptor: const MethodChannelLegacyKeystoreDecryptor(),
        onDone: (_) => startApp(),
      ),
    ));
  } else {
    startApp();
  }

  // Reklam ve mağaza servisleri arka planda başlar: mağaza bağlantısı
  // olmayan cihazlarda (emülatör gibi) queryProductDetails uzayabilir ve
  // arayüzü açılış ekranında bekletmemelidir.
  unawaited(ads.initialize());
  unawaited(iap.initialize());
  unawaited(AdTiming(preferences).ensureInstallTimeRecorded());
}
