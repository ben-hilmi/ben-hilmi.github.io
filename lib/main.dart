import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, visibleForTesting;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show SystemChrome;

import 'app.dart';
import 'app/app_dependencies.dart';
import 'core/constants/ad_constants.dart';
import 'core/constants/app_constants.dart';
import 'core/constants/design_tokens.dart';
import 'core/constants/theme_tokens.dart';
import 'core/crypto/key_manager.dart';
import 'core/error/app_logger.dart';
import 'core/error/global_error_handler.dart';
import 'core/error/safe_mode.dart';
import 'core/i18n/app_strings.dart';
import 'core/utils/memoria_feedback.dart';
import 'core/utils/presentation_preferences.dart';
import 'core/utils/system_chrome.dart';
import 'domain/repositories/ad_repository.dart';
import 'domain/repositories/iap_repository.dart';
import 'domain/services/journal_reminders.dart';
import 'domain/services/platform_locale.dart';
import 'data/datasources/biometric.dart';
import 'data/datasources/local_database.dart';
import 'data/datasources/preferences.dart';
import 'data/datasources/secure_storage.dart';
import 'data/migration/legacy_bridge.dart';
import 'data/repositories/ad_repository_impl.dart';
import 'data/repositories/desktop_noop_repositories.dart';
import 'data/repositories/iap_repository_impl.dart';
import 'data/repositories/journal_repository_impl.dart';
import 'data/repositories/security_repository_impl.dart';
import 'data/repositories/theme_repository_impl.dart';
import 'domain/services/ad_timing.dart';
import 'domain/services/pdf_export_service.dart';
import 'presentation/modals/app_dialog.dart';
import 'presentation/screens/crash_screen.dart';
import 'presentation/screens/legacy_migration_screen.dart';
import 'presentation/widgets/memoria_toast.dart';

@visibleForTesting
Widget buildFallbackCrashScreen({
  required CrashReport report,
  required CrashReporter reporter,
  Future<SafeModeService> Function()? safeModeFactory,
  VoidCallback? onRecovered,
  VoidCallback? onBack,
}) {
  bool resetting = false;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppThemes.midnight.toThemeData(),
    home: withSystemChrome(
      AppThemes.midnight,
      CrashScreen(
        report: report,
        language: reporter.language,
        onSafeMode: () async {
          if (resetting) return;
          resetting = true;
          try {
            final SafeModeService safeMode =
                await (safeModeFactory?.call() ??
                    SharedPreferencesStore.create().then(SafeModeService.new));
            await safeMode.reset();
          } on Object catch (error, stack) {
            AppLogger.warn('startup_safe_mode', error, stack);
          } finally {
            reporter.clear();
            onRecovered?.call();
            resetting = false;
          }
        },
        onBack: onBack ?? reporter.clear,
      ),
    ),
  );
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // A26 — ilk `AnnotatedRegion` çizilene kadar sistem çubukları koyu tema ile
  // uyumlu kalsın; native stiller yalnızca Flutter'dan önceki kareyi kapsar.
  SystemChrome.setSystemUIOverlayStyle(AppThemes.midnight.systemUiOverlayStyle);
  final GlobalKey<_StartupGateState> startupGateKey =
      GlobalKey<_StartupGateState>();
  installGlobalErrorHandler(
    buildCrashScreen: (CrashReport report, CrashReporter reporter) =>
        buildFallbackCrashScreen(
          report: report,
          reporter: reporter,
          onRecovered: () => unawaited(startupGateKey.currentState?._retry()),
          onBack: () => unawaited(startupGateKey.currentState?._retry()),
        ),
  );
  // Paint before platform storage, Keystore or store initialization can fail.
  runApp(_StartupGate(key: startupGateKey));
}

class _StartupData {
  _StartupData(
    this.preferences,
    this.secure,
    this.database,
    this.keys,
    this.needsMigration,
  );
  final PreferencesStore preferences;
  final SecureKeyValueStore secure;
  final LocalDatabase database;
  final KeyManager keys;
  final bool needsMigration;
  StreamSubscription<Set<String>>? purchases;
  IapRepository? iap;
  ThemeRepositoryImpl? theme;
  Future<void> dispose() async {
    await purchases?.cancel();
    purchases = null;
    iap?.dispose();
    await theme?.close();
    await database.close();
  }
}

class _StartupGate extends StatefulWidget {
  const _StartupGate({super.key});
  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate> {
  late Future<_StartupData> _storage;
  Future<AppDependencies>? _services;
  bool _migrationDone = false;
  bool _retrying = false;

  /// Migrasyon ekranı `MemoriaApp`'in dışında kurulduğu için kendi toast
  /// kanalını bu kök sağlar; uygulama açıldığında ana controller devralır.
  final MemoriaToastController _migrationToasts = MemoriaToastController();

  @override
  void dispose() {
    _migrationToasts.dispose();
    super.dispose();
  }

  Future<void> _retry() async {
    if (_retrying) return;
    _retrying = true;
    try {
      try {
        await (await _storage).dispose();
      } on Object {
        /* A failed bootstrap may own no services. */
      }
      if (!mounted) return;
      setState(() {
        _services = null;
        _migrationDone = false;
        _storage = _prepare();
      });
    } finally {
      _retrying = false;
    }
  }

  @override
  void initState() {
    super.initState();
    _storage = _prepare();
  }

  Future<_StartupData> _prepare() async {
    final PreferencesStore preferences = await SharedPreferencesStore.create();
    final SecureKeyValueStore secure = FlutterSecureKeyValueStore();
    // Yeni kullanıcıyı hiç var olmamış "önceki veri" ekranıyla karşılamayız.
    bool hasLegacy = false;
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        hasLegacy = await const MethodChannelLegacyKeystoreDecryptor()
            .hasLegacyWebViewData();
      } on Object {
        hasLegacy = false;
      }
    }
    final bool migrationSettled =
        await preferences.read(AppConstants.prefLegacyMigrationComplete) ==
            'true' ||
        await preferences.read(AppConstants.prefMigrationSkipped) == 'true';
    return _StartupData(
      preferences,
      secure,
      LocalDatabase(),
      KeyManager(SecureStorageKeyStore(secure)),
      hasLegacy && !migrationSettled,
    );
  }

  Future<AppDependencies> _createServices(_StartupData data) async {
    final PreferencesStore prefs = data.preferences;
    final String systemLanguage =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final String candidate =
        await prefs.read(AppConstants.prefLanguage) ?? systemLanguage;
    final String language = AppConstants.supportedLanguages.contains(candidate)
        ? candidate
        : 'en';
    // Launcher adı ve bildirim kanalları da uygulama diliyle aynı olsun.
    unawaited(PlatformLocale.setLanguage(language));
    MemoriaFeedback.enabled =
        await prefs.read(AppConstants.prefHapticsEnabled) != '0';
    MemoriaFeedback.soundEnabled =
        await prefs.read(AppConstants.prefSoundEnabled) != '0';
    MemoriaFeedback.nativeEnabled =
        defaultTargetPlatform == TargetPlatform.android;
    await PresentationPreferences.load(prefs);
    JournalReminders.instance.enabled =
        defaultTargetPlatform == TargetPlatform.android;
    // A6 — kullanıcı saatleri native plan kurulmadan önce yüklenir; kayıtlı
    // değer yoksa veya bozuksa varsayılan 18:00 / 11:00 kullanılır.
    JournalReminders.instance.setSchedule(
      ReminderSchedule.fromRaw(
        daily: await prefs.read(AppConstants.prefDailyReminderTime),
        past: await prefs.read(AppConstants.prefPastReminderTime),
      ),
    );
    await JournalReminders.instance.setPrivacy(
      await prefs.read(AppConstants.prefLockMode) != 'off',
    );
    await JournalReminders.instance.initialize();
    final bool windowsDesktop = defaultTargetPlatform == TargetPlatform.windows;
    final IapRepository iap = windowsDesktop
        ? const NoOpIapRepository()
        : StoreIapRepository(preferences: prefs, secure: data.secure);
    data.iap = iap;
    if (iap is StoreIapRepository) await iap.loadCachedPurchases();
    final ThemeRepositoryImpl theme = ThemeRepositoryImpl(
      preferences: prefs,
      rewards: data.secure,
      purchasedThemeIds: <String>{
        for (final String sku in iap.purchasedSkus)
          if (AdConstants.themeIdForSku(sku) != null)
            AdConstants.themeIdForSku(sku)!,
      },
    );
    data.theme = theme;
    await theme.initialize();
    data.purchases = iap.purchased.listen((Set<String> skus) {
      unawaited(
        theme.setPurchasedThemeIds(<String>{
          for (final String sku in skus)
            if (AdConstants.themeIdForSku(sku) != null)
              AdConstants.themeIdForSku(sku)!,
        }),
      );
    });
    final AdRepository ads = windowsDesktop
        ? const NoOpAdRepository()
        : AdMobAdRepository();
    final CrashReporter reporter = CrashReporter.instance..language = language;
    // PIN kayıtlarını SharedPreferences'tan Keystore'a taşımayı başlangıçta
    // tamamla; güvenli depoya geçmeden önce düz metin kopya kalmasın.
    final SecurityRepositoryImpl security = SecurityRepositoryImpl(
      preferences: prefs,
      secure: data.secure,
      biometrics: LocalAuthBiometricAuthenticator(),
    );
    await security.initialize();
    final AppDependencies dependencies = AppDependencies(
      journalRepository: JournalRepositoryImpl(
        dayStore: data.database,
        keyManager: data.keys,
      ),
      themeRepository: theme,
      preferences: prefs,
      securityRepository: security,
      adRepository: ads,
      iapRepository: iap,
      crashReporter: reporter,
      language: language,
      pdfExport: PrintingPdfExportService(),
    );
    // A23 dialog'u MaterialApp altındaki context'te açılır; burada yalnızca
    // context gerektirmeyen servisler başlatılır.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(iap.initialize());
      unawaited(AdTiming(prefs).ensureInstallTimeRecorded());
    });
    return dependencies;
  }

  /// A23 — UMP formu ilk kez açılmadan önce uygulama kendi bağlamını anlatır.
  /// Açıklama yalnızca bir kez gösterilir; onay kararı yine UMP'ye aittir.
  Future<void> _initializeAdsAfterExplanation(
    BuildContext context,
    PreferencesStore prefs,
    AdRepository ads,
    String language,
  ) async {
    final bool alreadyShown =
        await prefs.read(AppConstants.prefAdConsentIntroShown) == '1';
    if (!alreadyShown && context.mounted) {
      final AppStrings strings = AppStrings(language);
      final bool? acknowledged = await showMemoriaDialog<bool>(
        context: context,
        tokens: AppThemes.midnight,
        semanticLabel: strings.consentIntroTitle,
        barrierDismissible: false,
        builder: (BuildContext ctx) => AlertDialog(
          backgroundColor: AppThemes.midnight.modalBg,
          title: Text(
            strings.consentIntroTitle,
            style: TextStyle(color: AppThemes.midnight.foreground),
          ),
          content: Text(
            strings.consentIntroBody,
            style: TextStyle(color: AppThemes.midnight.secondaryText),
          ),
          actions: <Widget>[
            FilledButton(
              key: const Key('ad_consent_intro_accept'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(strings.consentIntroAccept),
            ),
          ],
        ),
      );
      if (acknowledged == true && context.mounted) {
        await prefs.write(AppConstants.prefAdConsentIntroShown, '1');
      }
    }
    await ads.initialize();
  }

  Widget _shell({bool failed = false}) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppThemes.midnight.toThemeData(),
    home: withSystemChrome(
      AppThemes.midnight,
      Scaffold(
        backgroundColor: const Color(0xFF121218),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(MemoriaRadius.modal),
                  child: Image.asset(
                    'assets/branding/memoria-launch.png',
                    width: 144,
                    height: 144,
                    semanticLabel: 'Memoria',
                  ),
                ),
                const SizedBox(height: 20),
                if (!failed)
                  const CircularProgressIndicator()
                else ...<Widget>[
                  Text(
                    AppStrings(
                      WidgetsBinding
                          .instance
                          .platformDispatcher
                          .locale
                          .languageCode,
                    ).loadError,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _retry,
                    child: Text(AppStrings.tr.retry),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<_StartupData>(
    future: _storage,
    builder: (BuildContext context, AsyncSnapshot<_StartupData> snapshot) {
      if (snapshot.hasError) return _shell(failed: true);
      final _StartupData? data = snapshot.data;
      if (data == null) return _shell();
      if (data.needsMigration && !_migrationDone) {
        return MemoriaToastScope(
          controller: _migrationToasts,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppThemes.midnight.toThemeData(),
            home: withSystemChrome(
              AppThemes.midnight,
              Stack(
                children: <Widget>[
                  LegacyMigrationScreen(
                    preferences: data.preferences,
                    dayStore: data.database,
                    keyManager: data.keys,
                    secureStore: data.secure,
                    decryptor: const MethodChannelLegacyKeystoreDecryptor(),
                    initialLanguage:
                        AppConstants.supportedLanguages.contains(
                          WidgetsBinding
                              .instance
                              .platformDispatcher
                              .locale
                              .languageCode,
                        )
                        ? WidgetsBinding
                              .instance
                              .platformDispatcher
                              .locale
                              .languageCode
                        : 'en',
                    onDone: (_) => setState(() => _migrationDone = true),
                    // Kaynak veri korunur ve migrasyon bayrağı yazılmaz; kullanıcı
                    // deftere girer, yedeğini elle içe aktarabilir. Sonraki
                    // açılışta aktarım yeniden denenir.
                    onContinue: () {
                      unawaited(
                        data.preferences.write(
                          AppConstants.prefMigrationSkipped,
                          'true',
                        ),
                      );
                      setState(() => _migrationDone = true);
                    },
                  ),
                  MemoriaToastHost(
                    controller: _migrationToasts,
                    tokens: AppThemes.midnight,
                  ),
                ],
              ),
            ),
          ),
        );
      }
      _services ??= _createServices(data);
      return FutureBuilder<AppDependencies>(
        future: _services,
        builder:
            (BuildContext context, AsyncSnapshot<AppDependencies> services) {
              if (services.hasError) return _shell(failed: true);
              if (!services.hasData) return _shell();
              return MemoriaApp.fromDependencies(
                services.data!,
                onDispose: () {
                  unawaited(data.dispose());
                },
                onReady: (BuildContext readyContext) =>
                    _initializeAdsAfterExplanation(
                      readyContext,
                      services.data!.preferences,
                      services.data!.adRepository,
                      services.data!.language,
                    ),
              );
            },
      );
    },
  );
}
