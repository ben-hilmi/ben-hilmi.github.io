import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/constants/app_constants.dart';
import '../../core/crypto/key_manager.dart';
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

class _LegacyMigrationScreenState extends State<LegacyMigrationScreen> {
  WebViewController? _controller;
  final Completer<LegacyWebExport> _export = Completer<LegacyWebExport>();
  MigrationResult? _result;
  String? _stage;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _stage = 'Eski veri kontrol ediliyor…';
    unawaited(_start());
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
      _stage = 'Notların aktarılıyor…';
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
      export = LegacyWebExport(error: 'Eski veri okunamadı: $error');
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
    await widget.preferences.write(AppConstants.prefMigratedV3, 'true');
    await _finish(const MigrationResult(MigrationStatus.noLegacyData));
  }

  @override
  Widget build(BuildContext context) {
    final MigrationResult? result = _result;
    final bool failed = result != null && !result.isSuccess;

    return Scaffold(
      body: Stack(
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
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (result == null)
                    const CircularProgressIndicator()
                  else
                    Icon(
                      failed
                          ? Icons.warning_amber_rounded
                          : Icons.check_circle_outline,
                      size: 44,
                      color: failed ? Colors.orange : Colors.green,
                    ),
                  const SizedBox(height: 20),
                  Text(
                    _stage ??
                        (failed
                            ? 'Eski notlar okunamadı. Verilerin silinmedi.'
                            : 'Notların aktarıldı ✓'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16),
                  ),
                  if (failed) ...<Widget>[
                    const SizedBox(height: 10),
                    const Text(
                      'Eski uygulamadan aldığın JSON yedeğini Ayarlar → Yedek '
                      'içe aktar ile yükleyebilirsin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                    if (result.message != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          result.message!,
                          textAlign: TextAlign.center,
                          style:
                              const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _continueManually,
                      child: const Text('Uygulamaya geç ve yedeği içe aktar'),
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
