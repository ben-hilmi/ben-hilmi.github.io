import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/semantic_colors.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/crypto/key_manager.dart';
import '../../data/models/journal_entry.dart';
import '../../core/i18n/app_locale.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';
import '../../data/datasources/local_database.dart';
import '../../data/datasources/preferences.dart';
import '../../data/migration/legacy_bridge.dart';
import '../../data/migration/legacy_migration_service.dart';
import '../../data/migration/legacy_web_export.dart';
import '../../data/datasources/secure_storage.dart';
import '../modals/app_dialog.dart';
import '../widgets/memoria_toast.dart';

/// PRD v3 §8 — tek seferlik, görünmez geçiş ekranı.
///
/// Uygulama WebView mimarisine döndürülmez. Yalnızca eski Capacitor
/// WebView'inin `https://localhost` / `http://localhost` origin'indeki IndexedDB'sine erişmek için
/// aynı origin'de kısa ömürlü bir WebView açılır. Eski veri silinmez; hata
/// durumunda migrasyon bayrağı yazılmaz ve yedek içe aktarma yolu sunulur.
class LegacyMigrationScreen extends StatefulWidget {
  const LegacyMigrationScreen({
    super.key,
    required this.preferences,
    required this.dayStore,
    required this.keyManager,
    required this.decryptor,
    required this.onDone,
    this.onContinue,
    this.secureStore,
    this.initialLanguage,
  });

  final PreferencesStore preferences;
  final SecureKeyValueStore? secureStore;
  final DayStore dayStore;
  final KeyManager keyManager;
  final LegacyKeystoreDecryptor decryptor;
  final void Function(MigrationResult result) onDone;

  /// Migrasyon okunamadığında kullanıcının deftere geçip yedeğini içe
  /// aktarmasına izin verir. Kaynak veri silinmez; sonraki açılışta migrasyon
  /// yeniden denenebilir.
  final VoidCallback? onContinue;

  /// A19: tercih okunana kadar sistem/kayıtlı dil ile başla; fallback Türkçe
  /// ilk karede yanıp geçmesin.
  final String? initialLanguage;

  @override
  State<LegacyMigrationScreen> createState() => _LegacyMigrationScreenState();
}

/// Yalnızca görsel durum: hangi yerelleştirilmiş aşama metni gösterilecek?
enum _MigrationStage { checking, importing }

/// Tema dışı küçük ölçülerin tek kaynağı (tipografi ve ilerleme şekli).
const double _kBrandTitleSize = 18;
const double _kBrandSubtitleSize = 12;
const double _kStatusTitleSize = 16;
const double _kHintSize = 13;
const double _kProgressRadius = 3;
const double _kShimmerRadius = 4;

class _LegacyMigrationScreenState extends State<LegacyMigrationScreen>
    with SingleTickerProviderStateMixin {
  WebViewController? _controller;
  bool _running = false;
  int _generation = 0;
  MigrationResult? _result;
  _MigrationStage? _stage;
  bool _done = false;
  bool _cancelled = false;

  /// A16: çakışan PIN'ler arasında kullanıcı seçimi (0 = HTTPS, 1 = HTTP).
  int? _pinConflictSource;

  /// A14: iki origin için dürüst ilerleme ve geçen süre.
  int _originCurrent = 0;
  int _originTotal = 2;
  double? _progressValue;
  int _elapsedSeconds = 0;
  Timer? _elapsedTimer;
  Timer? _inactivity;
  Completer<LegacyWebExport>? _exportCompleter;

  /// Tercih okunana kadar sistem/kayıtlı dil; yoksa güvenli Türkçe varsayılan.
  late AppStrings _strings;

  late final AnimationController _shimmer;
  late final CurvedAnimation _shimmerCurve;

  @override
  void initState() {
    super.initState();
    _strings = AppStrings(widget.initialLanguage ?? AppLocale.fallback);
    _stage = _MigrationStage.checking;
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _shimmerCurve = CurvedAnimation(parent: _shimmer, curve: Curves.easeInOut);
    _startElapsedTimer();
    unawaited(_loadStrings());
    unawaited(_start());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context) || _result != null) {
      _shimmer.stop();
    } else if (!_shimmer.isAnimating) {
      _shimmer.repeat();
    }
  }

  @override
  void dispose() {
    _generation++;
    _elapsedTimer?.cancel();
    _inactivity?.cancel();
    _shimmerCurve.dispose();
    _shimmer.dispose();
    super.dispose();
  }

  void _startElapsedTimer() {
    if (_elapsedTimer != null && _elapsedTimer!.isActive) return;
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted || _result != null || _cancelled) return;
      setState(() => _elapsedSeconds++);
    });
  }

  void _stopElapsed() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }

  Future<void> _loadStrings() async {
    final String? language = await widget.preferences.read(
      AppConstants.prefLanguage,
    );
    if (!mounted) return;
    setState(
      () => _strings = AppStrings(
        language ?? widget.initialLanguage ?? AppLocale.fallback,
      ),
    );
  }

  Future<void> _start() async {
    if (_running) return;
    _running = true;
    final int generation = ++_generation;
    if (mounted) {
      setState(() {
        _result = null;
        _stage = _MigrationStage.checking;
        _cancelled = false;
        _pinConflictSource = null;
        _elapsedSeconds = 0;
        _originCurrent = 0;
        _originTotal = 2;
        _progressValue = null;
      });
    }
    _startElapsedTimer();
    try {
      final LegacyMigrationService service = LegacyMigrationService(
        bridge: const InMemoryLegacyBridge(LegacyPayload(), hasLegacy: false),
        preferences: widget.preferences,
        dayStore: widget.dayStore,
        keyManager: widget.keyManager,
        secureStore: widget.secureStore,
      );
      MigrationResult result;
      // A committed SQLite recovery journal resumes without requiring the old WebView.
      if (await widget.dayStore.getMeta(LegacyMigrationService.recoveryKey) !=
          null) {
        result = await service.run();
      } else {
        // Check before any WebView (including advertising SDKs) creates directories.
        final bool nativeHasLegacy = await widget.decryptor
            .hasLegacyWebViewData();
        if (!nativeHasLegacy) {
          result = await service.run();
        } else {
          final DayStore store = widget.dayStore;
          if (store is! LargeJournalStore) {
            throw StateError('Migration staging unavailable');
          }
          await store.clearStagedDays();
          final LegacyWebPayloadConverter converter = LegacyWebPayloadConverter(
            decryptor: widget.decryptor,
          );
          final List<LegacyWebExport> preferences = <LegacyWebExport>[];
          final List<String> origins = <String>[
            'https://localhost/',
            'http://localhost/',
          ];
          _originTotal = origins.length;
          for (int index = 0; index < origins.length; index++) {
            if (!mounted || generation != _generation) return;
            final String origin = origins[index];
            setState(() {
              _originCurrent = index + 1;
              _progressValue = index / origins.length;
            });
            preferences.add(
              await _readOrigin(origin, generation, (
                LegacyWebExport packet,
              ) async {
                final LegacyWebConversion conversion = await converter.convert(
                  packet,
                  nativeHasLegacy: false,
                  encodeBackup: false,
                );
                final JournalEntries? entries = conversion.entries;
                if (entries == null) {
                  throw LegacyUnsupportedException(
                    conversion.payload.diagnostics ?? 'LEGACY_DAY_UNREADABLE',
                  );
                }
                for (final MapEntry<String, List<JournalEntry>> day
                    in entries.entries) {
                  await service.stageDay(store, day.key, day.value);
                }
              }),
            );
            if (!mounted || generation != _generation) return;
            setState(() => _progressValue = (index + 1) / origins.length);
          }
          String? pinOverride;
          final LegacyWebConversion metadata = await converter.convertMany(
            preferences,
            resolvePinConflict: (List<String> candidates) async {
              pinOverride = await _choosePin(candidates, generation);
              return pinOverride;
            },
          );
          if (metadata.hasLegacy && !metadata.payload.hasUsableData) {
            result = MigrationResult(
              MigrationStatus.failed,
              message: metadata.payload.diagnostics,
            );
          } else if (metadata.hasLegacy || await store.hasDays(staged: true)) {
            result = await service.commitStaged(
              store,
              metadata.payload,
              pinOverride: pinOverride,
            );
          } else {
            result = await service.run();
          }
        }
      }
      if (!mounted || generation != _generation) return;
      _stopElapsed();
      setState(() {
        _result = result;
        _stage = null;
        _controller = null;
        _shimmer.stop();
      });
      if (result.isSuccess) {
        await Future<void>.delayed(const Duration(milliseconds: 600));
        if (mounted && generation == _generation) await _finish(result);
      }
    } on Object catch (error) {
      if (mounted && generation == _generation) {
        _stopElapsed();
        setState(() {
          _result = MigrationResult(
            MigrationStatus.failed,
            message: error is LegacyUnsupportedException
                ? error.message
                : 'LEGACY_STORAGE_READ_INTERRUPTED',
          );
          _stage = null;
          _controller = null;
          _shimmer.stop();
        });
      }
    } finally {
      if (generation == _generation) _running = false;
    }
  }

  Future<LegacyWebExport> _readOrigin(
    String origin,
    int generation,
    Future<void> Function(LegacyWebExport) onDay,
  ) async {
    final Completer<LegacyWebExport> exported = Completer<LegacyWebExport>();
    _exportCompleter = exported;
    final List<String> chunks = <String>[];
    int receivedLength = 0;
    int packet = 0;
    bool writing = false;
    void fail(String error) {
      if (!exported.isCompleted) {
        exported.complete(LegacyWebExport(error: error));
      }
    }

    void resetTimeout() {
      _inactivity?.cancel();
      _inactivity = Timer(
        const Duration(seconds: 15),
        () => fail('LEGACY_EXPORT_TIMEOUT'),
      );
    }

    final String token = '$generation:${Uri.parse(origin).scheme}';
    final WebViewController controller = WebViewController();
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.addJavaScriptChannel(
      'MemoriaMigration',
      onMessageReceived: (JavaScriptMessage message) async {
        if (_cancelled || generation != _generation || exported.isCompleted) {
          return;
        }
        try {
          final Map<String, dynamic> event =
              jsonDecode(message.message) as Map<String, dynamic>;
          if (event['token'] != token) return;
          if (writing || event['packet'] != packet) {
            throw const FormatException('Invalid packet');
          }
          resetTimeout();
          if (event['type'] == 'chunk') {
            if (event['index'] != chunks.length || event['data'] is! String) {
              throw const FormatException('Invalid chunk');
            }
            final String chunk = event['data'] as String;
            receivedLength += chunk.length;
            if (receivedLength > 100 * 1024 * 1024) {
              throw const FormatException('Day too large');
            }
            chunks.add(chunk);
            return;
          }
          if (event['type'] != 'packet' || event['count'] != chunks.length) {
            throw const FormatException('Incomplete packet');
          }
          final LegacyWebExport data = LegacyWebExport.fromJson(
            jsonDecode(chunks.join()) as Map<String, dynamic>,
          );
          chunks.clear();
          receivedLength = 0;
          if (event['last'] == true) {
            exported.complete(data);
          } else {
            writing = true;
            // Wait for the SQLite write before letting the WebView send another day.
            _inactivity?.cancel();
            await onDay(data);
            if (generation != _generation || exported.isCompleted) return;
            final int receivedPacket = packet++;
            writing = false;
            resetTimeout();
            await controller.runJavaScript(
              'window.memoriaAcknowledge($receivedPacket)',
            );
          }
        } on LegacyUnsupportedException catch (error) {
          fail(error.message);
        } on Object {
          fail('LEGACY_EXPORT_INVALID');
        }
      },
    );
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (NavigationRequest request) {
          final Uri? uri = Uri.tryParse(request.url);
          return request.url == 'about:blank' ||
                  (uri?.host == 'localhost' &&
                      uri?.scheme == Uri.parse(origin).scheme)
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
      ),
    );
    if (!mounted) throw StateError('Migration disposed');
    setState(() {
      _controller = controller;
      _stage = _MigrationStage.importing;
    });
    await WidgetsBinding.instance.endOfFrame;
    try {
      resetTimeout();
      final String exportHtml = await rootBundle.loadString(
        'assets/legacy/export.html',
      );
      await controller.loadHtmlString(
        exportHtml.replaceAll('__MEMORIA_TOKEN__', token),
        baseUrl: origin,
      );
      final LegacyWebExport data = await exported.future;
      if (data.error != null) throw LegacyUnsupportedException(data.error!);
      return data;
    } finally {
      _inactivity?.cancel();
      if (identical(_exportCompleter, exported)) _exportCompleter = null;
      chunks.clear();
    }
  }

  Future<void> _finish(MigrationResult result) async {
    if (_done) return;
    _done = true;
    if (mounted) widget.onDone(result);
  }

  Future<void> _continueManually() async {
    MemoriaFeedback.kind(FeedbackKind.nav);
    if (!_shimmer.isAnimating) _shimmer.repeat();
    await _start();
  }

  /// A16: iki origin farklı PIN taşıyorsa kullanıcıya görünür seçim sunar.
  /// Seçim, recovery journal'a yazılmadan önce uygulanır; iptal/değerlendirme
  /// durumunda ilk (HTTPS) PIN korunur.
  Future<String?> _choosePin(List<String> candidates, int generation) async {
    if (!mounted || _cancelled || generation != _generation) return null;
    final AppStrings strings = _strings;
    final int? selected = await showMemoriaDialog<int>(
      context: context,
      tokens: AppThemes.midnight,
      semanticLabel: strings.migrationPinConflictTitle,
      barrierDismissible: false,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: AppThemes.midnight.modalBg,
        title: Text(
          strings.migrationPinConflictTitle,
          style: TextStyle(color: AppThemes.midnight.foreground),
        ),
        content: Text(
          strings.migrationPinConflictDesc,
          style: TextStyle(color: AppThemes.midnight.secondaryText),
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('migration_pin_http'),
            onPressed: () => Navigator.of(ctx).pop(1),
            child: Text(
              strings.migrationPinHttp,
              style: TextStyle(color: AppThemes.midnight.secondaryText),
            ),
          ),
          FilledButton(
            key: const Key('migration_pin_https'),
            onPressed: () => Navigator.of(ctx).pop(0),
            child: Text(strings.migrationPinHttps),
          ),
        ],
      ),
    );
    if (selected == null ||
        selected < 0 ||
        selected >= candidates.length ||
        !mounted ||
        _cancelled ||
        generation != _generation) {
      return null;
    }
    setState(() => _pinConflictSource = selected);
    return candidates[selected];
  }

  /// A15: devam eden aktarımda geri tuşu veya İptal önce onay ister.
  Future<void> _confirmStop() async {
    if (_result != null || _cancelled || !mounted) return;
    final AppStrings strings = _strings;
    final bool? confirmed = await showMemoriaDialog<bool>(
      context: context,
      tokens: AppThemes.midnight,
      semanticLabel: strings.migrationExitTitle,
      barrierDismissible: false,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: AppThemes.midnight.modalBg,
        title: Text(
          strings.migrationExitTitle,
          style: TextStyle(color: AppThemes.midnight.foreground),
        ),
        content: Text(
          strings.migrationExitDesc,
          style: TextStyle(color: AppThemes.midnight.secondaryText),
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('migration_exit_dismiss'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              strings.cancel,
              style: TextStyle(color: AppThemes.midnight.secondaryText),
            ),
          ),
          FilledButton(
            key: const Key('migration_exit_confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(strings.migrationStop),
          ),
        ],
      ),
    );
    if (confirmed == true) _cancel();
  }

  /// A14: WebView köprüsünü ve zaman aşımlarını durdurur; kaynak veriye
  /// dokunmaz. Kullanıcı daha sonra yeniden deneyebilir veya elle devam eder.
  void _cancel() {
    if (_result != null || _cancelled) return;
    MemoriaFeedback.kind(FeedbackKind.destructive);
    _cancelled = true;
    _generation++;
    _inactivity?.cancel();
    final Completer<LegacyWebExport>? completer = _exportCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete(LegacyWebExport(error: 'LEGACY_EXPORT_CANCELLED'));
    }
    _running = false;
    _stopElapsed();
    if (!mounted) return;
    setState(() {
      _result = MigrationResult(MigrationStatus.failed);
      _stage = null;
      _controller = null;
      _shimmer.stop();
    });
  }

  /// Başarısız migrasyonda bile kullanıcıyı uygulamaya sokar. Kaynak depolar
  /// korunur; kullanıcı Ayarlar → Yedekleme üzerinden yedeğini içe aktarabilir.
  Future<void> _continueWithoutMigration() async {
    if (_done) return;
    _done = true;
    MemoriaFeedback.kind(FeedbackKind.nav);
    final VoidCallback? onContinue = widget.onContinue;
    if (onContinue != null) {
      onContinue();
      return;
    }
    final MigrationResult? result = _result;
    if (result != null) widget.onDone(result);
  }

  Future<void> _copyDiagnostics() async {
    final String? message = _result?.message;
    if (message == null || message.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: message));
    if (!mounted) return;
    MemoriaToastScope.show(
      context,
      _strings.copySuccess,
      type: MemoriaToastType.success,
    );
  }

  /// A18 — "kurtarma desteği" vaadi uydurma bir bağlantı yerine uygulama
  /// içindeki gerçek yedeği geri yükleme akışına yönlendirilir.
  Future<void> _showRecoveryHelp() async {
    if (!mounted) return;
    MemoriaFeedback.kind(FeedbackKind.tap);
    final AppStrings strings = _strings;
    final ThemeTokens tokens = AppThemes.midnight;
    await showMemoriaDialog<void>(
      context: context,
      tokens: tokens,
      semanticLabel: strings.migrationRecoveryHelp,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: tokens.modalBg,
        title: Text(
          strings.migrationRecoveryHelp,
          style: TextStyle(color: tokens.foreground),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              strings.migrationBackupHint,
              style: TextStyle(color: tokens.secondaryText),
            ),
            const SizedBox(height: 12),
            Text(
              '${strings.settings} → ${strings.settingsSecurity} → '
              '${strings.restoreFromBackup}',
              style: TextStyle(color: tokens.foreground),
            ),
          ],
        ),
        actions: <Widget>[
          FilledButton(
            key: const Key('migration_recovery_help_close'),
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(strings.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens tokens = AppThemes.midnight;
    final ThemeData theme = tokens.toThemeData();
    final AppStrings strings = _strings;
    final MigrationResult? result = _result;
    final bool failed = result != null && !result.isSuccess;
    final bool loading = result == null;

    final String statusText = _cancelled
        ? strings.migrationCancelled
        : switch (_stage) {
            _MigrationStage.checking => strings.migrationChecking,
            _MigrationStage.importing =>
              _originCurrent > 0
                  ? strings.migrationProgress(_originCurrent, _originTotal)
                  : strings.migrationImporting,
            null => failed ? strings.migrationFailed : strings.migrationSuccess,
          };

    // WCAG 1.4.4: kullanıcı ölçeği 1.8'e kadar korunur; içerik kaydırılabilir.
    final TextScaler scaler = MediaQuery.textScalerOf(context)
        .clamp(minScaleFactor: .85, maxScaleFactor: 1.8);

    return Theme(
      data: theme,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: Scaffold(
          backgroundColor: tokens.appBg,
          body: PopScope(
            key: const Key('migration_pop_scope'),
            canPop: false,
            onPopInvokedWithResult: (bool didPop, Object? result) {
              if (didPop) return;
              unawaited(_confirmStop());
            },
            child: SafeArea(
              // The hidden 1x1 WebView must not size the visible screen.
              child: SizedBox.expand(
                child: Stack(
                  children: <Widget>[
                    // JS'nin çalışması için WebView ağaçta olmalı; kullanıcıya görünmez.
                    if (_controller != null)
                      Opacity(
                        opacity: 0,
                        child: SizedBox(
                          width: 1,
                          height: 1,
                          child: WebViewWidget(
                            key: ValueKey<WebViewController>(_controller!),
                            controller: _controller!,
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 24,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: MemoriaGeometry.noticeMaxWidth,
                            ),
                            child: _progressCard(
                              context: context,
                              tokens: tokens,
                              theme: theme,
                              strings: strings,
                              loading: loading,
                              failed: failed,
                              statusText: statusText,
                              message: result?.message,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _brandHeader(ThemeTokens tokens, AppStrings strings) {
    return Row(
      children: <Widget>[
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[tokens.highlight, tokens.accentStrong],
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: tokens.highlight.withValues(alpha: .28),
                blurRadius: 14,
              ),
            ],
          ),
          child: Icon(
            Icons.auto_stories_rounded,
            size: 20,
            color: ThemeAccents.accessibleAccentFill(tokens.id).color,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                AppConstants.appName,
                style: TextStyle(
                  color: tokens.foreground,
                  fontSize: _kBrandTitleSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                strings.migrationHeaderSubtitle,
                style: TextStyle(
                  color: tokens.secondaryText,
                  fontSize: _kBrandSubtitleSize,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _progressCard({
    required BuildContext context,
    required ThemeTokens tokens,
    required ThemeData theme,
    required AppStrings strings,
    required bool loading,
    required bool failed,
    required String statusText,
    required String? message,
  }) {
    final Color statusColor = loading
        ? tokens.highlight
        : failed
        ? tokens.danger
        : MemoriaSemanticColors.success(tokens.id);
    final IconData statusIcon = loading
        ? Icons.auto_stories_rounded
        : failed
        ? Icons.warning_amber_rounded
        : Icons.check_circle_outline;

    return AnimatedContainer(
      duration: motionDuration(context, MemoriaGeometry.cardOpacity),
      curve: smoothOutCurve,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(MemoriaGeometry.modalRadius),
        border: Border.all(
          color: failed
              ? tokens.danger.withValues(alpha: .45)
              : tokens.accentBorder,
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[tokens.cardBg, tokens.cardBgFocus],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: failed
                ? tokens.danger.withValues(alpha: .12)
                : tokens.cardShadowFocus,
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _brandHeader(tokens, strings),
          const SizedBox(height: 20),
          Divider(color: tokens.navBorder, height: 1),
          const SizedBox(height: 20),
          Semantics(
            container: true,
            liveRegion: true,
            label: failed
                ? '$statusText. ${strings.migrationBackupHint}'
                : statusText,
            child: ExcludeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: AnimatedContainer(
                      duration: motionDuration(
                        context,
                        MemoriaGeometry.successPop,
                      ),
                      curve: smoothOutCurve,
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: loading
                            ? tokens.accentSoft
                            : statusColor.withValues(alpha: .14),
                        border: Border.all(
                          color: statusColor.withValues(alpha: .4),
                        ),
                      ),
                      child: loading
                          ? Icon(statusIcon, size: 24, color: tokens.highlight)
                          : Icon(statusIcon, size: 26, color: statusColor),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    statusText,
                    textAlign: TextAlign.center,
                    style:
                        theme.textTheme.titleMedium?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w600,
                        ) ??
                        TextStyle(
                          color: statusColor,
                          fontSize: _kStatusTitleSize,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  if (_pinConflictSource != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      strings.migrationPinConflictNotice(
                        _pinConflictSource == 0
                            ? strings.migrationPinHttps
                            : strings.migrationPinHttp,
                      ),
                      textAlign: TextAlign.center,
                      style:
                          theme.textTheme.bodySmall?.copyWith(
                            color: tokens.secondaryText,
                          ) ??
                          TextStyle(
                            color: tokens.secondaryText,
                            fontSize: _kHintSize,
                          ),
                    ),
                  ],
                  if (loading) ...<Widget>[
                    const SizedBox(height: 18),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(_kProgressRadius),
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        // Belirli origin ilerlemesi varsa kullan; yoksa
                        // azaltılmış harekette sabit, normalde belirsiz kal.
                        value: reduceMotion(context)
                            ? (_progressValue ?? .45)
                            : _progressValue,
                        backgroundColor: tokens.accentSoft,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          tokens.highlight,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            strings.migrationElapsed(_elapsedSeconds),
                            style:
                                theme.textTheme.bodySmall?.copyWith(
                                  color: tokens.secondaryText,
                                ) ??
                                TextStyle(
                                  color: tokens.secondaryText,
                                  fontSize: _kHintSize,
                                ),
                          ),
                        ),
                        TextButton(
                          key: const Key('migration_cancel'),
                          onPressed: _confirmStop,
                          style: TextButton.styleFrom(
                            foregroundColor: tokens.secondaryText,
                            minimumSize: const Size(
                              0,
                              MemoriaGeometry.minimumTouchTarget,
                            ),
                          ),
                          child: Text(strings.cancel),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _shimmerBars(context, tokens),
                  ],
                  if (failed) ...<Widget>[
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: tokens.danger.withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(
                          MemoriaGeometry.modalRadiusCompact * .7,
                        ),
                        border: Border.all(
                          color: tokens.danger.withValues(alpha: .28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            strings.migrationBackupHint,
                            textAlign: TextAlign.center,
                            style:
                                theme.textTheme.bodySmall?.copyWith(
                                  color: tokens.secondaryText,
                                ) ??
                                TextStyle(
                                  color: tokens.secondaryText,
                                  fontSize: _kHintSize,
                                ),
                          ),
                          if (message != null) ...<Widget>[
                            const SizedBox(height: 6),
                            TextButton.icon(
                              onPressed: _copyDiagnostics,
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: Text(strings.copyDetails),
                              style: TextButton.styleFrom(
                                foregroundColor: tokens.danger,
                                minimumSize: const Size(
                                  0,
                                  MemoriaGeometry.minimumTouchTarget,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _continueManually,
                            style: FilledButton.styleFrom(
                              backgroundColor: tokens.danger,
                              foregroundColor: theme.colorScheme.onError,
                              minimumSize: const Size(
                                0,
                                MemoriaGeometry.minimumTouchTarget,
                              ),
                            ),
                            child: Text(strings.retry),
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            key: const Key('migration_recovery_help'),
                            onPressed: _showRecoveryHelp,
                            icon: const Icon(
                              Icons.help_outline_rounded,
                              size: 18,
                            ),
                            label: Text(strings.migrationRecoveryHelp),
                            style: TextButton.styleFrom(
                              foregroundColor: tokens.danger,
                              minimumSize: const Size(
                                0,
                                MemoriaGeometry.minimumTouchTarget,
                              ),
                            ),
                          ),
                          if (widget.onContinue != null) ...<Widget>[
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: _continueWithoutMigration,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: tokens.secondaryText,
                                minimumSize: const Size(
                                  0,
                                  MemoriaGeometry.minimumTouchTarget,
                                ),
                              ),
                              child: Text(strings.migrationContinue),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _shimmerBars(BuildContext context, ThemeTokens tokens) {
    final bool still = reduceMotion(context);
    return AnimatedBuilder(
      animation: _shimmer,
      builder: (BuildContext context, Widget? child) {
        final double shift = still ? 0 : _shimmerCurve.value * 2 - 1;
        return Column(
          children: <Widget>[
            _shimmerLine(tokens, widthFactor: .94, shift: shift),
            const SizedBox(height: 8),
            _shimmerLine(tokens, widthFactor: .68, shift: shift),
          ],
        );
      },
    );
  }

  Widget _shimmerLine(
    ThemeTokens tokens, {
    required double widthFactor,
    required double shift,
  }) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: 8,
        decoration: BoxDecoration(
          color: tokens.cardBgFocus,
          borderRadius: BorderRadius.circular(_kShimmerRadius),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_kShimmerRadius),
          child: ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (Rect bounds) => LinearGradient(
              begin: Alignment(shift - .8, 0),
              end: Alignment(shift + .8, 0),
              colors: <Color>[
                tokens.cardBgFocus,
                tokens.accentSoft.withValues(alpha: .95),
                tokens.cardBgFocus,
              ],
              stops: const <double>[0, .5, 1],
            ).createShader(bounds),
            child: Container(color: tokens.cardBgFocus),
          ),
        ),
      ),
    );
  }
}
