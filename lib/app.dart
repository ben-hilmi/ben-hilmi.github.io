import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app/app_dependencies.dart';
import 'app/app_dependency_scope.dart';
import 'core/constants/app_constants.dart';
import 'core/constants/theme_tokens.dart';
import 'core/error/global_error_handler.dart';
import 'core/i18n/app_strings.dart';
import 'core/i18n/backup_strings.dart';
import 'core/utils/motion.dart';
import 'core/utils/presentation_preferences.dart';
import 'core/error/safe_mode.dart';
import 'data/datasources/preferences.dart';
import 'domain/repositories/ad_repository.dart';
import 'domain/repositories/iap_repository.dart';
import 'domain/repositories/journal_repository.dart';
import 'domain/repositories/security_repository.dart';
import 'domain/repositories/theme_repository.dart';
import 'domain/services/backup_file_service.dart';
import 'domain/services/pdf_export_service.dart';
import 'domain/services/platform_locale.dart';
import 'presentation/blocs/journal/journal_bloc.dart';
import 'presentation/blocs/journal/journal_event.dart';
import 'presentation/blocs/lock/lock_bloc.dart';
import 'presentation/blocs/lock/lock_event.dart';
import 'presentation/blocs/theme/theme_bloc.dart';
import 'presentation/blocs/theme/theme_event.dart';
import 'presentation/blocs/theme/theme_state.dart';
import 'presentation/modals/backup_modal.dart';
import 'presentation/screens/crash_screen.dart';
import 'presentation/screens/home_deck.dart';
import 'presentation/widgets/lock_gate.dart';
import 'presentation/widgets/memoria_toast.dart';

/// Uygulama kökü: repository ve BLoC'ları ağacın üstünde sağlar.
/// Testler aynı widget'ı bellek içi repository'lerle besleyebilir.
class MemoriaApp extends StatefulWidget {
  /// Tüm servisler zorunludur: üretimde sessiz fake/no-op fallback'i olmamalı,
  /// bir bağımlılık unutulduğunda derleme zamanında hata verilmelidir. Testler
  /// kendi fake'lerini açıkça enjekte eder.
  const MemoriaApp({
    super.key,
    required this.journalRepository,
    required this.themeRepository,
    required this.preferences,
    required this.securityRepository,
    required this.adRepository,
    required this.iapRepository,
    required this.crashReporter,
    this.language = 'tr',
    required this.pdfExport,
    this.onDispose,
    this.onRestoreBackup,
  });

  /// Production ve testler tek bir tipli bağımlılık paketi üzerinden de
  /// kurulabilir. Mevcut named constructor test uyumluluğu için korunur.
  factory MemoriaApp.fromDependencies(
    AppDependencies dependencies, {
    Key? key,
    VoidCallback? onDispose,
    Future<bool> Function(BuildContext context)? onRestoreBackup,
  }) => MemoriaApp(
    key: key,
    onDispose: onDispose,
    onRestoreBackup: onRestoreBackup,
    journalRepository: dependencies.journalRepository,
    themeRepository: dependencies.themeRepository,
    preferences: dependencies.preferences,
    securityRepository: dependencies.securityRepository,
    adRepository: dependencies.adRepository,
    iapRepository: dependencies.iapRepository,
    crashReporter: dependencies.crashReporter,
    language: dependencies.language,
    pdfExport: dependencies.pdfExport,
  );

  final JournalRepository journalRepository;
  final ThemeRepository themeRepository;
  final PreferencesStore preferences;
  final SecurityRepository securityRepository;
  final AdRepository adRepository;
  final IapRepository iapRepository;
  final CrashReporter crashReporter;
  final String language;
  final PdfExportService pdfExport;

  /// PIN kurtarma dialogundaki geri yükleme eylemini testlerde değiştirmek
  /// için kullanılır. Verilmezse gerçek yedek dosya akışı çalışır.
  final Future<bool> Function(BuildContext context)? onRestoreBackup;

  /// Production'da `main()` dışarıda tuttuğu IAP stream aboneliğini buradan
  /// iptal eder. Testlerde verilmezse davranış değişmez.
  final VoidCallback? onDispose;

  @override
  State<MemoriaApp> createState() => _MemoriaAppState();
}

class _MemoriaAppState extends State<MemoriaApp> {
  /// Kilit ekranı `MaterialApp.builder` içinde, Navigator'ın üstünde kurulur.
  /// Dialog'ların geçerli bir Navigator context'i bulabilmesi için anahtar
  /// gerekir; aksi hâlde "PIN'i unuttum" dokunması sessizce patlar.
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  /// Uygulama genelinde tek toast kanalı. Ekranlar kendi
  /// `ScaffoldMessenger`'larını açmaz; hepsi bu kuyruğa yazar.
  final MemoriaToastController _toasts = MemoriaToastController();

  late final AdRepository _ads;
  late final IapRepository _iap;
  late final CrashReporter _reporter;
  late final SafeModeService _safeMode;
  late AppDependencies _dependencies;
  late String _language;

  /// `BlocBuilder<ThemeBloc>` tema durum değişimlerinde yeniden build olur.
  /// Ana ekranı her seferinde yeniden yaratmak `HomeDeck`'i dispose edip
  /// bekleyen reklam zamanlayıcılarının ölmüş notifier'lara yazmasına yol
  /// açıyordu. Yalnızca dil değiştiğinde yeni bir deck oluştur.
  Widget? _deck;
  String? _deckLanguage;

  /// Dil değişimi BLoC ürettiği metinlere de yansıtılır. BlocProvider
  /// create alanlarında tutulan referanslar, State context'i provider'ın
  /// üstünde olduğu için kullanılır.
  JournalBloc? _journalBloc;
  LockBloc? _lockBloc;
  ThemeBloc? _themeBloc;

  @override
  void initState() {
    super.initState();
    PresentationPreferences.themePreview.addListener(_previewChanged);
    _ads = widget.adRepository;
    _iap = widget.iapRepository;
    _reporter = widget.crashReporter;
    _safeMode = SafeModeService(widget.preferences);
    _language = widget.language;
    _reporter.language = _language;
    _buildDependencies();
  }

  void _previewChanged() {
    if (mounted) setState(() {});
  }

  /// Bağımlılık paketi bir kez kurulur; her build'de yeni nesne üretilmez.
  /// Dil değiştiğinde provider ağacındaki `AppStrings` değerinin yenilenmesi
  /// için paket yeniden oluşturulur.
  void _buildDependencies() {
    _dependencies = AppDependencies(
      journalRepository: widget.journalRepository,
      themeRepository: widget.themeRepository,
      preferences: widget.preferences,
      securityRepository: widget.securityRepository,
      adRepository: _ads,
      iapRepository: _iap,
      crashReporter: _reporter,
      language: _language,
      pdfExport: widget.pdfExport,
    );
  }

  /// Kilitliyken PIN kurtarma: yedek dosyayı seç, geri yükle, başarılıysa
  /// PIN'i kaldır. Geri yükleme iptal edilirse kilit değişmez.
  Future<bool> _restoreFromBackup(BuildContext context) async {
    final AppDependencies deps = _dependencies;
    final BackupFileService files = PlatformBackupFileService();
    final BackupPickedFile? picked;
    try {
      picked = await files.pick();
    } on Object {
      // Dosya seçici hatası kullanıcıya görünmez kalmasın; kilit açık kalır.
      _toasts.show(
        BackupStrings(_language).failed,
        type: MemoriaToastType.error,
      );
      return false;
    }
    if (picked == null || !context.mounted) return false;
    final BuildContext navContext =
        _navigatorKey.currentState?.overlay?.context ?? context;

    final String? result = await showBackupFlow(
      context: navContext,
      tokens: context.read<ThemeBloc>().state.tokens,
      strings: AppStrings(_language),
      backupStrings: BackupStrings(_language),
      language: _language,
      repository: deps.journalRepository,
      prefs: deps.preferences,
      files: files,
      mode: BackupMode.review,
      picked: picked,
    );
    if (result == null || result.isEmpty || !context.mounted) return false;
    final Completer<bool> cleared = Completer<bool>();
    context.read<LockBloc>().add(LockPinCleared(completion: cleared));
    final bool unlocked = await cleared.future;
    if (unlocked) {
      // `showBackupFlow` mesajı geri yükleme özetini taşır; kurtarma
      // akışında da kullanıcıya gösterilmelidir.
      _toasts.show(result, type: MemoriaToastType.success);
    }
    return unlocked;
  }

  @override
  void didUpdateWidget(covariant MemoriaApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.language != oldWidget.language) {
      _language = widget.language;
      _reporter.language = _language;
      _buildDependencies();
    }
  }

  @override
  void dispose() {
    // Enjekte edilmiş olsalar bile servislerin sahibi uygulamadır: production
    // örnekleri de burada kapanır (test fake'leri tekrar dispose'a toleranslı).
    PresentationPreferences.themePreview.removeListener(_previewChanged);
    _toasts.dispose();
    final JournalRepository journal = widget.journalRepository;
    final ThemeRepository themes = widget.themeRepository;
    final VoidCallback? afterClose = widget.onDispose;
    unawaited(() async {
      try {
        await journal.close();
        await themes.close();
      } finally {
        afterClose?.call();
      }
    }());
    _ads.dispose();
    _iap.dispose();
    super.dispose();
  }

  Future<void> _startSafeMode() async {
    await _safeMode.reset(
      afterReset: () =>
          widget.themeRepository.select(AppConstants.defaultThemeId),
    );
    _reporter.clear();
  }

  void _changeLanguage(String language) {
    if (language == _language) return;
    unawaited(widget.preferences.write(AppConstants.prefLanguage, language));
    unawaited(PlatformLocale.setLanguage(language));
    _language = language;
    _reporter.language = language;
    // BLoC ürettiği metinler (kaydetme, PIN, kilit, ödül) dil değişiminde
    // eski dilde kalmasın: olayları ilgili BLoC'lara da ilet.
    _journalBloc?.add(JournalLanguageChanged(language));
    _lockBloc?.add(LockLanguageChanged(language));
    _themeBloc?.add(ThemeLanguageChanged(language));
    _buildDependencies();
    setState(() {});
  }

  Widget _deckFor() {
    final Widget? cached = _deck;
    if (cached != null && _deckLanguage == _language) return cached;
    final HomeDeck deck = HomeDeck(
      language: _language,
      onLanguageChanged: _changeLanguage,
    );
    _deck = deck;
    _deckLanguage = _language;
    return deck;
  }

  /// Status bar / navigation bar, o anki tema yüzeyiyle aynı renkte olur.
  /// `AnnotatedRegion` MaterialApp'in kendi overlay'inden sonra okunduğu için
  /// tema değişiminde sistem çubukları bir kare gecikmeden güncellenir.
  Widget _systemChrome(ThemeTokens tokens, Widget child) =>
      AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: tokens.isDark
              ? Brightness.light
              : Brightness.dark,
          statusBarBrightness: tokens.isDark
              ? Brightness.dark
              : Brightness.light,
          systemNavigationBarColor: tokens.appBg,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarIconBrightness: tokens.isDark
              ? Brightness.light
              : Brightness.dark,
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<CrashReport?>(
      valueListenable: _reporter.current,
      builder: (BuildContext context, CrashReport? crash, Widget? _) {
        if (crash != null) {
          return MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppThemes.midnight.toThemeData(),
            home: _systemChrome(
              AppThemes.midnight,
              CrashScreen(
                report: crash,
                language: _language,
                onSafeMode: _startSafeMode,
                onBack: _reporter.clear,
              ),
            ),
          );
        }

        final AppDependencies deps = _dependencies;

        final List<BlocProvider<dynamic>> blocs = <BlocProvider<dynamic>>[
          BlocProvider<JournalBloc>(
            create: (_) => _journalBloc = JournalBloc(
              repository: deps.journalRepository,
              language: deps.language,
            )..add(const JournalStarted()),
          ),
          BlocProvider<ThemeBloc>(
            create: (_) => _themeBloc = ThemeBloc(
              repository: deps.themeRepository,
              language: deps.language,
            )..add(const ThemeStarted()),
          ),
          BlocProvider<LockBloc>(
            create: (_) => _lockBloc = LockBloc(
              repository: deps.securityRepository,
              preferences: deps.preferences,
              language: deps.language,
            )..add(const LockAppStarted()),
          ),
        ];

        return AppDependencyScope(
          dependencies: deps,
          child: MultiBlocProvider(
            providers: blocs,
            child: BlocBuilder<ThemeBloc, ThemeState>(
              builder: (BuildContext context, ThemeState theme) {
                final Widget deck = _deckFor();
                final ThemeTokens activeTokens =
                    PresentationPreferences.themePreview.value ?? theme.tokens;
                final ThemeData data = activeTokens.toThemeData();
                return MaterialApp(
                  title: AppConstants.appName,
                  debugShowCheckedModeBanner: false,
                  theme: data,
                  builder: (BuildContext context, Widget? navigator) =>
                      _systemChrome(
                        activeTokens,
                        Stack(
                          children: <Widget>[
                            MemoriaToastScope(
                              controller: _toasts,
                              // Kilit ekranı ana Navigator'ın üstünde kurulduğu
                              // için dialog'ların görünebilmesi için ayrı bir
                              // overlay Navigator gerekir. Aksi hâlde PIN
                              // kurtarma penceresi Offstage ağacın içinde kalır
                              // ve asla görünmez.
                              child: Navigator(
                                key: _navigatorKey,
                                pages: <Page<void>>[
                                  _LockRootPage(
                                    child: LockGate(
                                      language: _language,
                                      onRestoreBackup:
                                          widget.onRestoreBackup ??
                                          _restoreFromBackup,
                                      navigatorKey: _navigatorKey,
                                      child:
                                          navigator ?? const SizedBox.shrink(),
                                    ),
                                  ),
                                ],
                                onDidRemovePage: (_) {},
                              ),
                            ),
                            MemoriaToastHost(
                              controller: _toasts,
                              tokens: activeTokens,
                            ),
                          ],
                        ),
                      ),
                  // `AnimatedTheme` MaterialApp'in MediaQuery'sinin altında
                  // kurulmalı; aksi hâlde reduceMotion dışarıdaki BlocBuilder
                  // context'inde okunur ve cihaz ayarı görünmez.
                  home: Builder(
                    builder: (BuildContext mediaContext) => AnimatedTheme(
                      key: const Key('app_theme_transition'),
                      data: data,
                      duration: themeDuration(mediaContext),
                      curve: motionCurve(mediaContext, Curves.easeOutCubic),
                      child: deck,
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Kilit katmanını overlay Navigator'ın kök sayfası olarak taşır.
///
/// Dialog'lar bu Navigator'a açılır; kilit ekranı ana Navigator'ın üstünde
/// durduğu için PIN kurtarma pencereleri ancak bu katmanla görünür olur.
class _LockRootPage extends Page<void> {
  const _LockRootPage({required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) =>
      MaterialPageRoute<void>(settings: this, builder: (_) => child);
}
