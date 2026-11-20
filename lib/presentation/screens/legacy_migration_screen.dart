import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/semantic_colors.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/crypto/key_manager.dart';
import '../../core/i18n/app_locale.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';
import '../../data/datasources/local_database.dart';
import '../../data/datasources/preferences.dart';
import '../../data/migration/legacy_bridge.dart';
import '../../data/migration/legacy_migration_service.dart';
import '../../data/migration/legacy_web_export.dart';
import '../../data/migration/migration_registry.dart';

/// PRD v3 §8 — tek seferlik, görünmez geçiş ekranı.
///
/// Uygulama WebView mimarisine döndürülmez. Yalnızca eski Capacitor
/// WebView'inin `http://localhost` origin'indeki IndexedDB'sine erişmek için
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
  });

  final PreferencesStore preferences;
  final DayStore dayStore;
  final KeyManager keyManager;
  final LegacyKeystoreDecryptor decryptor;
  final void Function(MigrationResult result) onDone;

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
const double _kErrorSize = 11;
const double _kProgressRadius = 3;
const double _kShimmerRadius = 4;

class _LegacyMigrationScreenState extends State<LegacyMigrationScreen>
    with SingleTickerProviderStateMixin {
  WebViewController? _controller;
  final Completer<LegacyWebExport> _export = Completer<LegacyWebExport>();
  MigrationResult? _result;
  _MigrationStage? _stage;
  bool _done = false;

  /// Tercih edilen dil okunana kadar güvenli Türkçe varsayılan.
  AppStrings _strings = const AppStrings(AppLocale.fallback);

  late final AnimationController _shimmer;
  late final CurvedAnimation _shimmerCurve;

  @override
  void initState() {
    super.initState();
    _stage = _MigrationStage.checking;
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _shimmerCurve = CurvedAnimation(parent: _shimmer, curve: Curves.easeInOut);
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
    _shimmer.dispose();
    super.dispose();
  }

  Future<void> _loadStrings() async {
    final String? language =
        await widget.preferences.read(AppConstants.prefLanguage);
    if (!mounted) return;
    setState(() => _strings = AppStrings(language ?? AppLocale.fallback));
  }

  Future<void> _start() async {
    // Native kontrolü WebView OLUŞTURULMADAN ÖNCE yapılmalıdır; aksi halde
    // migration WebView'i boş bir IndexedDB dizini oluşturur ve "eski veri
    // var" yanlış tespit edilir.
    bool nativeHasLegacy;
    try {
      nativeHasLegacy = await widget.decryptor.hasLegacyWebViewData();
    } on Object {
      nativeHasLegacy = true; // Şüphe durumunda bayrak yazılmasın.
    }

    final WebViewController controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'MemoriaMigration',
        onMessageReceived: (JavaScriptMessage message) {
          if (_export.isCompleted) return;
          try {
            _export.complete(
              LegacyWebExport.fromJson(
                jsonDecode(message.message) as Map<String, dynamic>,
              ),
            );
          } on Object catch (error) {
            _export.complete(LegacyWebExport(error: error.toString()));
          }
        },
      );

    if (!mounted) return;
    setState(() {
      _controller = controller;
      _stage = _MigrationStage.importing;
    });
    // WebViewWidget'ın bağlanması için bir frame beklenir.
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;

    unawaited(
      controller
          .loadHtmlString(_exportHtml, baseUrl: 'http://localhost/')
          .catchError((Object error) {
        if (!_export.isCompleted) {
          _export.complete(LegacyWebExport(error: error.toString()));
        }
      }),
    );
    unawaited(_readAndImport(nativeHasLegacy));
  }

  Future<void> _readAndImport(bool nativeHasLegacy) async {
    LegacyWebExport export;
    try {
      export = await _export.future.timeout(const Duration(seconds: 25));
    } on Object catch (error) {
      export = LegacyWebExport(
        error: _strings.migrationReadError(error.toString()),
      );
    }

    // Eski Capacitor deposu hiç yoksa (temiz kurulum) geçici WebView'in
    // hatası kullanıcıyı bu ekranda tutmamalı; normal açılışa geçilebilir.
    if (!nativeHasLegacy && export.error != null) {
      export = const LegacyWebExport();
    }

    final LegacyWebConversion conversion =
        await LegacyWebPayloadConverter(decryptor: widget.decryptor).convert(
      export,
      nativeHasLegacy: nativeHasLegacy,
    );

    final List<MigrationResult> results = await createDefaultMigrationRegistry(
      bridge: InMemoryLegacyBridge(
        conversion.payload,
        hasLegacy: conversion.hasLegacy,
      ),
      preferences: widget.preferences,
      dayStore: widget.dayStore,
      keyManager: widget.keyManager,
    ).runPending();

    final MigrationResult result = results.isEmpty
        ? const MigrationResult(MigrationStatus.alreadyDone)
        : results.first;

    if (!mounted) return;
    setState(() {
      _result = result;
      _stage = null;
      _shimmer.stop();
    });

    if (result.isSuccess) {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      await _finish(result);
    }
  }

  Future<void> _finish(MigrationResult result) async {
    if (_done) return;
    _done = true;
    if (mounted) widget.onDone(result);
  }

  /// Kullanıcı "yedeği içe aktar" yolunu seçtiğinde bayrağı kendisi onaylar.
  /// Böylece bir sonraki açılışta ekran tekrar çıkmaz; eski veri silinmez.
  Future<void> _continueManually() async {
    MemoriaFeedback.selection();
    await widget.preferences.write(AppConstants.prefMigratedV3, 'true');
    await _finish(const MigrationResult(MigrationStatus.noLegacyData));
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens tokens = AppThemes.midnight;
    final ThemeData theme = tokens.toThemeData();
    final AppStrings strings = _strings;
    final MigrationResult? result = _result;
    final bool failed = result != null && !result.isSuccess;
    final bool loading = result == null;

    final String statusText = switch (_stage) {
      _MigrationStage.checking => strings.migrationChecking,
      _MigrationStage.importing => strings.migrationImporting,
      null => failed ? strings.migrationFailed : strings.migrationSuccess,
    };

    // Aşırı erişilebilirlik ölçeğinde Even'ın taşmaması için üst sınır.
    final TextScaler scaler = MediaQuery.textScalerOf(context).clamp(
      minScaleFactor: .85,
      maxScaleFactor: 1.35,
    );

    return Theme(
      data: theme,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: Scaffold(
          backgroundColor: tokens.appBg,
          body: SafeArea(
            child: Stack(
              children: <Widget>[
                // JS'nin çalışması için WebView ağaçta olmalı; kullanıcıya görünmez.
                if (_controller != null)
                  Opacity(
                    opacity: 0,
                    child: SizedBox(
                      width: 1,
                      height: 1,
                      child: WebViewWidget(controller: _controller!),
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
                color: tokens.highlight.withOpacity(.28),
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
          color: failed ? tokens.danger.withOpacity(.45) : tokens.accentBorder,
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[tokens.cardBg, tokens.cardBgFocus],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: failed
                ? tokens.danger.withOpacity(.12)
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
            label:
                failed && message != null ? '$statusText $message' : statusText,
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
                            : statusColor.withOpacity(.14),
                        border: Border.all(color: statusColor.withOpacity(.4)),
                      ),
                      child: loading
                          ? Icon(
                              statusIcon,
                              size: 24,
                              color: tokens.highlight,
                            )
                          : Icon(statusIcon, size: 26, color: statusColor),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    statusText,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w600,
                        ) ??
                        TextStyle(
                          color: statusColor,
                          fontSize: _kStatusTitleSize,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  if (loading) ...<Widget>[
                    const SizedBox(height: 18),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(_kProgressRadius),
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        value: reduceMotion(context) ? .45 : null,
                        backgroundColor: tokens.accentSoft,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(tokens.highlight),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _shimmerBars(context, tokens),
                  ],
                  if (failed) ...<Widget>[
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: tokens.danger.withOpacity(.08),
                        borderRadius: BorderRadius.circular(
                          MemoriaGeometry.modalRadiusCompact * .7,
                        ),
                        border: Border.all(
                          color: tokens.danger.withOpacity(.28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            strings.migrationBackupHint,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                                  color: tokens.secondaryText,
                                ) ??
                                TextStyle(
                                  color: tokens.secondaryText,
                                  fontSize: _kHintSize,
                                ),
                          ),
                          if (message != null) ...<Widget>[
                            const SizedBox(height: 10),
                            Text(
                              message,
                              key: const Key('migration_error_detail'),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelSmall?.copyWith(
                                    color: tokens.danger,
                                  ) ??
                                  TextStyle(
                                    color: tokens.danger,
                                    fontSize: _kErrorSize,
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
                            child: Text(strings.migrationContinue),
                          ),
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
                tokens.accentSoft.withOpacity(.95),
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

const String _exportHtml = r'''
<!doctype html><html><head><meta charset="utf-8"></head><body><script>
(function () {
  var CHANNEL = 'MemoriaMigration';
  function send(value) { window[CHANNEL].postMessage(JSON.stringify(value)); }
  function openDB() {
    return new Promise(function (resolve, reject) {
      var request = indexedDB.open('MemoriaJournalDB', 2);
      request.onupgradeneeded = function () {
        var db = request.result;
        ['diary_entries_store', 'encrypted_days_v2', 'journal_metadata']
          .forEach(function (name) {
            if (!db.objectStoreNames.contains(name)) db.createObjectStore(name);
          });
      };
      request.onsuccess = function () { resolve(request.result); };
      request.onerror = function () { reject(request.error); };
    });
  }
  function readAll(store) {
    return new Promise(function (resolve, reject) {
      var out = {};
      var cursor = store.openCursor();
      cursor.onsuccess = function () {
        var item = cursor.result;
        if (item) { out[String(item.key)] = item.value; item.continue(); }
        else { resolve(out); }
      };
      cursor.onerror = function () { reject(cursor.error); };
    });
  }
  function decodeBase64(value) {
    return Uint8Array.from(atob(value), function (c) { return c.charCodeAt(0); });
  }
  (async function () {
    try {
      var db = await openDB();
      var tx = db.transaction(
        ['diary_entries_store', 'encrypted_days_v2', 'journal_metadata'],
        'readonly'
      );
      // Üç imleç de aynı tick içinde açılır; transaction aktif kalır.
      var sealedPromise = readAll(tx.objectStore('encrypted_days_v2'));
      var metaPromise = readAll(tx.objectStore('journal_metadata'));
      var legacyPromise = readAll(tx.objectStore('diary_entries_store'));
      var sealed = await sealedPromise;
      var meta = await metaPromise;
      var legacy = await legacyPromise;

      var browserKey = meta['browser_key'];
      var plain = {}, errors = {};
      for (var date in sealed) {
        var record = sealed[date];
        if (record && record.version === 2 && record.provider === 'web') {
          if (!browserKey) { errors[date] = 'BROWSER_KEY_MISSING'; continue; }
          try {
            var decrypted = await crypto.subtle.decrypt(
              { name: 'AES-GCM', iv: decodeBase64(record.iv),
                additionalData: new TextEncoder().encode(date) },
              browserKey,
              decodeBase64(record.data)
            );
            plain[date] = new TextDecoder().decode(decrypted);
          } catch (error) { errors[date] = String(error); }
        }
      }

      var local = {};
      for (var i = 0; i < localStorage.length; i++) {
        var key = localStorage.key(i);
        local[key] = localStorage.getItem(key);
      }
      var legacyData = legacy['user_entries_data'];
      var hasLegacy = Object.keys(sealed).length > 0 ||
        (legacyData && Object.keys(legacyData).length > 0);

      send({
        sealedDays: sealed,
        plainDays: plain,
        errors: errors,
        legacyEntries: legacyData || {},
        localStore: local,
        migratedV2: meta['migrated_v2'] === true,
        hasLegacy: !!hasLegacy
      });
    } catch (error) {
      send({ error: String((error && error.message) || error) });
    }
  })();
})();
</script></body></html>
''';
