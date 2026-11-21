import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app/app_dependencies.dart';
import 'app/app_dependency_scope.dart';
import 'core/constants/app_constants.dart';
import 'core/constants/theme_tokens.dart';
import 'core/error/global_error_handler.dart';
import 'core/utils/motion.dart';
import 'core/utils/presentation_preferences.dart';
import 'core/error/safe_mode.dart';
import 'data/datasources/preferences.dart';
import 'data/repositories/ad_repository_impl.dart';
import 'data/repositories/iap_repository_impl.dart';
import 'data/repositories/security_repository_impl.dart';
import 'domain/repositories/ad_repository.dart';
import 'domain/repositories/iap_repository.dart';
import 'domain/repositories/journal_repository.dart';
import 'domain/repositories/security_repository.dart';
import 'domain/repositories/theme_repository.dart';
import 'domain/services/pdf_export_service.dart';
import 'presentation/blocs/journal/journal_bloc.dart';
import 'presentation/blocs/journal/journal_event.dart';
import 'presentation/blocs/lock/lock_bloc.dart';
import 'presentation/blocs/lock/lock_event.dart';
import 'presentation/blocs/theme/theme_bloc.dart';
import 'presentation/blocs/theme/theme_event.dart';
import 'presentation/blocs/theme/theme_state.dart';
import 'presentation/screens/crash_screen.dart';
import 'presentation/screens/home_deck.dart';
import 'presentation/widgets/lock_gate.dart';

/// Uygulama kökü: repository ve BLoC'ları ağacın üstünde sağlar.
/// Testler aynı widget'ı bellek içi repository'lerle besleyebilir.
class MemoriaApp extends StatefulWidget {
  const MemoriaApp({
    super.key,
    required this.journalRepository,
    required this.themeRepository,
    required this.preferences,
    this.securityRepository,
    this.adRepository,
    this.iapRepository,
    this.crashReporter,
    this.language = 'tr',
    this.pdfExport = const NoOpPdfExportService(),
    this.onDispose,
  });

  /// Production ve testler tek bir tipli bağımlılık paketi üzerinden de
  /// kurulabilir. Mevcut named constructor test uyumluluğu için korunur.
  factory MemoriaApp.fromDependencies(
    AppDependencies dependencies, {
    Key? key,
    VoidCallback? onDispose,
  }) => MemoriaApp(
    key: key,
    onDispose: onDispose,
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
  final SecurityRepository? securityRepository;
  final AdRepository? adRepository;
  final IapRepository? iapRepository;
  final CrashReporter? crashReporter;
  final String language;
  final PdfExportService pdfExport;

  /// Production'da `main()` dışarıda tuttuğu IAP stream aboneliğini buradan
  /// iptal eder. Testlerde verilmezse davranış değişmez.
  final VoidCallback? onDispose;

  @override
  State<MemoriaApp> createState() => _MemoriaAppState();
}

class _MemoriaAppState extends State<MemoriaApp> {
  late final AdRepository _ads;
  late final IapRepository _iap;
  late final CrashReporter _reporter;
  late final SafeModeService _safeMode;
  late String _language;

  /// `BlocBuilder<ThemeBloc>` tema durum değişimlerinde yeniden build olur.
  /// Ana ekranı her seferinde yeniden yaratmak `HomeDeck`'i dispose edip
  /// bekleyen reklam zamanlayıcılarının ölmüş notifier'lara yazmasına yol
  /// açıyordu. Yalnızca dil değiştiğinde yeni bir deck oluştur.
  Widget? _deck;
  String? _deckLanguage;

  @override
  void initState() {
    super.initState();
    PresentationPreferences.themePreview.addListener(_previewChanged);
    _ads = widget.adRepository ?? FakeAdRepository();
    _iap = widget.iapRepository ?? FakeIapRepository();
    _reporter = widget.crashReporter ?? CrashReporter.instance;
    _safeMode = SafeModeService(widget.preferences);
    _language = widget.language;
    _reporter.language = _language;
  }

  void _previewChanged() {
    if (mounted) setState(() {});
  }

  /// Widgetconstructor'ı test uyumluluğu için esnek kaldı; provider ağacı ise
  /// daima tek ve tipli bir [AppDependencies] örneğinden beslenir.
  AppDependencies get _dependencies => AppDependencies(
    journalRepository: widget.journalRepository,
    themeRepository: widget.themeRepository,
    preferences: widget.preferences,
    securityRepository:
        widget.securityRepository ?? const NoOpSecurityRepository(),
    adRepository: _ads,
    iapRepository: _iap,
    crashReporter: _reporter,
    language: _language,
    pdfExport: widget.pdfExport,
  );

  @override
  void didUpdateWidget(covariant MemoriaApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.language != oldWidget.language) {
      _language = widget.language;
      _reporter.language = _language;
    }
  }

  @override
  void dispose() {
    // Enjekte edilmiş olsalar bile servislerin sahibi uygulamadır: production
    // örnekleri de burada kapanır (test fake'leri tekrar dispose'a toleranslı).
    PresentationPreferences.themePreview.removeListener(_previewChanged);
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
    setState(() => _language = language);
    _reporter.language = language;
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
              ),
            ),
          );
        }

        final AppDependencies deps = _dependencies;

        final List<BlocProvider<dynamic>> blocs = <BlocProvider<dynamic>>[
          BlocProvider<JournalBloc>(
            create: (_) => JournalBloc(
              repository: deps.journalRepository,
              language: deps.language,
            )..add(const JournalStarted()),
          ),
          BlocProvider<ThemeBloc>(
            create: (_) => ThemeBloc(
              repository: deps.themeRepository,
              language: deps.language,
            )..add(const ThemeStarted()),
          ),
          BlocProvider<LockBloc>(
            create: (_) => LockBloc(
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
                        LockGate(
                          language: _language,
                          child: navigator ?? const SizedBox.shrink(),
                        ),
                      ),
                  home: AnimatedTheme(
                    data: data,
                    duration: themeDuration(context),
                    curve: motionCurve(context, Curves.easeOutCubic),
                    child: deck,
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
