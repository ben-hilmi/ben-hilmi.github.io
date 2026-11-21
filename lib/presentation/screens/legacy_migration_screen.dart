import 'dart:async';
import 'dart:convert';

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
    this.secureStore,
  });

  final PreferencesStore preferences;
  final SecureKeyValueStore? secureStore;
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
  bool _running = false;
  int _generation = 0;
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
    _generation++;
    _shimmerCurve.dispose();
    _shimmer.dispose();
    super.dispose();
  }

  Future<void> _loadStrings() async {
    final String? language = await widget.preferences.read(
      AppConstants.prefLanguage,
    );
    if (!mounted) return;
    setState(() => _strings = AppStrings(language ?? AppLocale.fallback));
  }

  Future<void> _start() async {
    if (_running) return;
    _running = true;
    final int generation = ++_generation;
    if (mounted) {
      setState(() {
        _result = null;
        _stage = _MigrationStage.checking;
      });
    }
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
          for (final String origin in <String>[
            'https://localhost/',
            'http://localhost/',
          ]) {
            if (!mounted || generation != _generation) return;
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
          }
          final LegacyWebConversion metadata = await converter.convertMany(
            preferences,
          );
          if (metadata.hasLegacy && !metadata.payload.hasUsableData) {
            result = MigrationResult(
              MigrationStatus.failed,
              message: metadata.payload.diagnostics,
            );
          } else if (metadata.hasLegacy || await store.hasDays(staged: true)) {
            result = await service.commitStaged(store, metadata.payload);
          } else {
            result = await service.run();
          }
        }
      }
      if (!mounted || generation != _generation) return;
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
      _running = false;
    }
  }

  Future<LegacyWebExport> _readOrigin(
    String origin,
    int generation,
    Future<void> Function(LegacyWebExport) onDay,
  ) async {
    final Completer<LegacyWebExport> exported = Completer<LegacyWebExport>();
    final List<String> chunks = <String>[];
    int receivedLength = 0;
    int packet = 0;
    bool writing = false;
    Timer? inactivity;
    void fail(String error) {
      if (!exported.isCompleted) {
        exported.complete(LegacyWebExport(error: error));
      }
    }

    void resetTimeout() {
      inactivity?.cancel();
      inactivity = Timer(
        const Duration(seconds: 90),
        () => fail('LEGACY_EXPORT_TIMEOUT'),
      );
    }

    final String token = '$generation:${Uri.parse(origin).scheme}';
    final WebViewController controller = WebViewController();
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.addJavaScriptChannel(
      'MemoriaMigration',
      onMessageReceived: (JavaScriptMessage message) async {
        if (generation != _generation || exported.isCompleted) return;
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
            inactivity?.cancel();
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
      await controller.loadHtmlString(
        _exportHtml.replaceAll('__MEMORIA_TOKEN__', token),
        baseUrl: origin,
      );
      final LegacyWebExport data = await exported.future;
      if (data.error != null) throw LegacyUnsupportedException(data.error!);
      return data;
    } finally {
      inactivity?.cancel();
      chunks.clear();
    }
  }

  Future<void> _finish(MigrationResult result) async {
    if (_done) return;
    _done = true;
    if (mounted) widget.onDone(result);
  }

  Future<void> _continueManually() async {
    MemoriaFeedback.selection();
    if (!_shimmer.isAnimating) _shimmer.repeat();
    await _start();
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

    // WCAG 1.4.4: kullanıcı ölçeği 1.8'e kadar korunur; içerik kaydırılabilir.
    final TextScaler scaler = MediaQuery.textScalerOf(
      context,
    ).clamp(minScaleFactor: .85, maxScaleFactor: 1.8);

    return Theme(
      data: theme,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: Scaffold(
          backgroundColor: tokens.appBg,
          body: SafeArea(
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
            label: failed && message != null
                ? '$statusText $message'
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
                  if (loading) ...<Widget>[
                    const SizedBox(height: 18),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(_kProgressRadius),
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        value: reduceMotion(context) ? .45 : null,
                        backgroundColor: tokens.accentSoft,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          tokens.highlight,
                        ),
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
                            const SizedBox(height: 10),
                            Text(
                              message,
                              key: const Key('migration_error_detail'),
                              textAlign: TextAlign.center,
                              style:
                                  theme.textTheme.labelSmall?.copyWith(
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
                            child: Text(strings.retry),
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

const String _exportHtml = r'''
<!doctype html><html><head><meta charset="utf-8"></head><body><script>
(async function () {
  'use strict';
  var token = '__MEMORIA_TOKEN__', packet = 0, unblock, db;
  window.memoriaAcknowledge = function (index) {
    if (index === packet && unblock) { var resolve = unblock; unblock = null; resolve(); }
  };
  function post(value) {
    value.token = token; value.packet = packet;
    window.MemoriaMigration.postMessage(JSON.stringify(value));
  }
  async function send(value, last) {
    var data = JSON.stringify(value), size = 32768, count = Math.ceil(data.length / size);
    var ack = last ? null : new Promise(function (resolve) { unblock = resolve; });
    for (var i = 0; i < count; i++) post({type:'chunk', index:i, data:data.slice(i*size,(i+1)*size)});
    post({type:'packet', count:count, last:last});
    if (ack) { await ack; packet++; }
  }
  function openExisting() {
    return new Promise(function (resolve, reject) {
      var missing = false, request = indexedDB.open('MemoriaJournalDB');
      request.onupgradeneeded = function () { missing = true; request.transaction.abort(); };
      request.onsuccess = function () { resolve(request.result); };
      request.onerror = function () { if (missing) resolve(null); else reject(request.error); };
      request.onblocked = function () { reject(new Error('INDEXEDDB_BLOCKED')); };
    });
  }
  function read(store, request) {
    return new Promise(function (resolve, reject) {
      if (!db || !db.objectStoreNames.contains(store)) { resolve(undefined); return; }
      var tx = db.transaction(store, 'readonly');
      var result = request(tx.objectStore(store));
      tx.oncomplete = function () { resolve(result.result); };
      tx.onabort = tx.onerror = function () { reject(tx.error); };
    });
  }
  function bytes(value) { return Uint8Array.from(atob(value), function(c) { return c.charCodeAt(0); }); }
  function requireMap(value) {
    if (!value || typeof value !== 'object' || Array.isArray(value)) throw new Error('LEGACY_INVALID_MAP');
    return value;
  }
  try {
    db = await openExisting();
    var meta = 'journal_metadata', days = 'encrypted_days_v2';
    var metaKeys = await read(meta, function (store) { return store.getAllKeys(); }) || [];
    if (metaKeys.some(function (key) { return String(key).startsWith('unreadable:'); })) {
      await send({error:'LEGACY_ARCHIVED_RECORDS_REQUIRE_RECOVERY'}, true); return;
    }
    var browserKey = await read(meta, function (store) { return store.get('browser_key'); });
    var migrated = await read(meta, function (store) { return store.get('migrated_v2'); });
    var dates = await read(days, function (store) { return store.getAllKeys(); }) || [];
    for (var date of dates) {
      var record = await read(days, function (store) { return store.get(date); });
      if (!record) throw new Error('LEGACY_DAY_MISSING');
      if (record.provider === 'web') {
        var decrypted = await crypto.subtle.decrypt({
          name:'AES-GCM',iv:bytes(record.iv),additionalData:new TextEncoder().encode(date)
        }, browserKey, bytes(record.data));
        await send({sealedDays:{[date]:{version:record.version,provider:'web'}},
          plainDays:{[date]:new TextDecoder('utf-8',{fatal:true}).decode(decrypted)}}, false);
      } else {
        await send({sealedDays:{[date]:record}}, false);
      }
    }
    // The oldest stores used a single value. Hold at most one such value
    // at a time and release each day after it has been staged.
    if (migrated !== true) {
      var old = await read('diary_entries_store', function (store) { return store.get('user_entries_data'); });
      if (old !== undefined && old !== null) {
        requireMap(old);
        for (var date of Object.keys(old)) {
          await send({legacyEntries:{[date]:old[date]}}, false);
          delete old[date];
        }
      }
      old = null;
    }
    var fallback = localStorage.getItem('diary_local_entries');
    if (fallback !== null) {
      var localDays = requireMap(JSON.parse(fallback));
      fallback = null;
      for (var date of Object.keys(localDays)) {
        await send({legacyEntries:{[date]:localDays[date]}}, false);
        delete localDays[date];
      }
    }
    var preferences = Object.create(null);
    for (var i = 0; i < localStorage.length; i++) {
      var key = localStorage.key(i);
      if (key && key !== 'diary_local_entries') preferences[key] = localStorage.getItem(key);
    }
    await send({localStore:preferences}, true);
  } catch (error) {
    await send({error:'LEGACY_ORIGIN_READ_FAILED'}, true);
  } finally {
    if (db) db.close();
  }
})();
</script></body></html>
''';
