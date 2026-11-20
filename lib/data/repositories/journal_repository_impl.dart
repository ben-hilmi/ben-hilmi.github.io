import 'dart:async';
import 'dart:convert';

import '../../core/constants/crypto_constants.dart';
import '../../core/crypto/aes_gcm.dart';
import '../../core/crypto/backup_codec.dart';
import '../../core/crypto/day_key_missing_exception.dart';
import '../../core/crypto/key_manager.dart';
import '../../core/error/app_logger.dart';
import '../../domain/repositories/journal_repository.dart';
import '../datasources/local_database.dart';
import '../models/backup_model.dart';
import '../models/day_record.dart';
import '../models/journal_entry.dart';

/// [JournalRepository] yerel şifreli SQLite uygulaması.
///
/// Günler AES-GCM ile saklanır (AAD = dateKey); taslak/çöp extras'ı da aynı
/// anahtarla, sabit AAD token'ı ile şifrelenir. Bozuk bir gün kaydı atlanır ama
/// veritabanından silinmez. Yükleme tek bir in-flight future ile paylaşılır;
/// hiçbir yazma işlemi yükleme bitmeden cache'i değiştiremez.
class JournalRepositoryImpl implements JournalRepository {
  JournalRepositoryImpl({
    required this.dayStore,
    required this.keyManager,
    DayCipher? cipher,
  }) : _cipher = cipher ?? DayCipher();

  final DayStore dayStore;
  final KeyManager keyManager;
  final DayCipher _cipher;
  final StreamController<JournalEntries> _controller =
      StreamController<JournalEntries>.broadcast();

  static const String _extrasKey = CryptoConstants.extrasAad;

  JournalEntries _cache = <String, List<JournalEntry>>{};
  Map<String, DraftModel> _drafts = <String, DraftModel>{};
  List<TrashItem> _trash = <TrashItem>[];

  /// Eşzamanlı çağrıların tamamının beklediği tek yükleme future'ı.
  /// Hata durumunda temizlenir; `JournalStarted` yeniden deneyebilir.
  Future<void>? _loadFuture;

  /// v1 düz metin extras okunduysa sonraki yazmada şifreli zarfı yaz.
  bool _extrasNeedReencrypt = false;

  @override
  Stream<JournalEntries> watchAll() async* {
    await _ensureLoaded();
    yield _copy(_cache);
    yield* _controller.stream;
  }

  @override
  Future<JournalEntries> snapshot() async {
    await _ensureLoaded();
    return _copy(_cache);
  }

  @override
  Future<void> upsertDay(String dateKey, List<JournalEntry> entries) async {
    if (!BackupCodec.validDateKey(dateKey)) {
      throw ArgumentError.value(dateKey, 'dateKey', 'Invalid date key');
    }
    // Load tamamlanmadan cache'e yazma yapılmaz; aksi halde in-flight load
    // yeni değeri eski anlık görüntüyle ezebilir.
    await _ensureLoaded();
    if (entries.isEmpty) {
      await dayStore.deleteDay(dateKey);
      _cache.remove(dateKey);
    } else {
      await _writeDay(dateKey, entries);
      _cache[dateKey] = List<JournalEntry>.from(entries);
    }
    _emit();
  }

  @override
  Future<void> deleteEntry(String dateKey, String entryId) async {
    await _ensureLoaded();
    final List<JournalEntry> remaining = (_cache[dateKey] ?? <JournalEntry>[])
        .where((JournalEntry entry) => entry.id != entryId)
        .toList();
    await upsertDay(dateKey, remaining);
  }

  @override
  Future<BackupResult> exportBackup() async {
    await _ensureLoaded();
    final String content = BackupCodec.encode(
      _cache,
      drafts: _drafts,
      trash: _trash,
    );
    return BackupResult(
      content: content,
      days: _cache.length,
      entries: _cache.values.fold<int>(
        0,
        (int sum, List<JournalEntry> list) => sum + list.length,
      ),
    );
  }

  @override
  Future<ImportSummary> importBackup(String content) async {
    await _ensureLoaded();
    final BackupModel incoming = BackupCodec.decode(content);
    final MergeResult merged = BackupCodec.mergeFull(
      _cache,
      _drafts,
      _trash,
      incoming,
    );

    for (final MapEntry<String, List<JournalEntry>> item
        in merged.entries.entries) {
      await _writeDay(item.key, item.value);
    }
    _cache = merged.entries;
    _drafts = merged.drafts;
    _trash = merged.trash;
    await _persistExtras();
    _emit();

    return ImportSummary(
      days: incoming.entries.length,
      added: merged.count,
      duplicates: merged.duplicates,
      conflicts: merged.conflicts,
      draftConflicts: merged.draftConflicts,
    );
  }

  @override
  Future<void> close() async {
    if (!_controller.isClosed) await _controller.close();
  }

  // ------------------------------------------------------------------ inner

  /// Aynı yüklemeyi birden çok aboneliğe/çağrıya paylaştırır.
  Future<void> _ensureLoaded() {
    final Future<void>? pending = _loadFuture;
    if (pending != null) return pending;
    final Future<void> loading = _load();
    _loadFuture = loading;
    loading.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        // Yalnızca bu yükleme hâlâ aktifse temizle; retry yeni bir future açar.
        if (identical(_loadFuture, loading)) _loadFuture = null;
        AppLogger.warn('journal_load', error, stack);
      },
    );
    return loading;
  }

  Future<void> _load() async {
    // Önce anahtar ve gün satırları okunur. Şifreli veri varken anahtar
    // yoksa/geçersizse asla yeni anahtar üretilmez.
    final List<int>? existingKey = await keyManager.readValidDayKey();
    final Map<String, DayRecord> days = await dayStore.readAllDays();
    if (days.isNotEmpty && existingKey == null) {
      throw const DayKeyMissingException();
    }
    final List<int> key = existingKey ?? await keyManager.getOrCreateDayKey();

    final JournalEntries entries = <String, List<JournalEntry>>{};
    var unreadableDays = 0;
    for (final MapEntry<String, DayRecord> item in days.entries) {
      if (!BackupCodec.validDateKey(item.key)) continue;
      try {
        final String plain = await _cipher.open(
          dateKey: item.key,
          sealed: item.value.sealed,
          key: key,
        );
        entries[item.key] = BackupCodec.decodeDayEntries(item.key, plain);
      } on Exception catch (error, stack) {
        // Bozuk kayıt atlanır; veritabanında bırakılır. Not içeriği loglanmaz.
        unreadableDays++;
        AppLogger.warn('journal_day_decrypt', error, stack);
        continue;
      }
    }
    if (unreadableDays > 0) {
      AppLogger.warn(
        'journal_day_decrypt_count:$unreadableDays',
        StateError('unreadable day records skipped'),
      );
    }

    await _loadExtras(key);
    _cache = entries;
  }

  Future<void> _loadExtras(List<int> key) async {
    final String? raw = await dayStore.getMeta(_extrasKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return;

      final Object? rawSealed = decoded['sealed'];
      final Map? envelope = rawSealed is Map ? rawSealed : null;
      final bool hasEnvelope = envelope != null &&
          (decoded['version'] as num?)?.toInt() ==
              CryptoConstants.extrasEnvelopeVersion;

      final String plain;
      if (envelope != null && hasEnvelope) {
        plain = await _cipher.open(
          dateKey: CryptoConstants.extrasAad,
          sealed: SealedDay.fromJson(envelope.cast<String, dynamic>()),
          key: key,
        );
      } else {
        // v1 düz metin: geriye uyumluluk. Sonraki yazmada şifrelenir.
        plain = jsonEncode(<String, dynamic>{
          'format': 'memoria-full',
          'version': 1,
          'entries': <String, dynamic>{},
          'drafts': decoded['drafts'] ?? <String, dynamic>{},
          'trash': decoded['trash'] ?? <dynamic>[],
        });
        _extrasNeedReencrypt = true;
      }

      final BackupModel backup = BackupCodec.decode(plain);
      _drafts = backup.drafts;
      _trash = backup.trash;
      if (_extrasNeedReencrypt) await _persistExtras();
    } on Exception catch (error, stack) {
      // Bozuk extras günleri etkilemez; okunamayan extras atlanır.
      AppLogger.warn('journal_extras_decrypt', error, stack);
    }
  }

  Future<void> _writeDay(String dateKey, List<JournalEntry> entries) async {
    final List<int> key = await keyManager.getOrCreateDayKey();
    final String plain = jsonEncode(
      entries.map((JournalEntry entry) => entry.toJson()).toList(),
    );
    final SealedDay sealed = await _cipher.seal(
      dateKey: dateKey,
      plainText: plain,
      key: key,
      provider: CryptoConstants.androidProvider,
    );
    await dayStore.upsertDay(DayRecord.fromSealed(dateKey, sealed));
  }

  Future<void> _persistExtras() async {
    final List<int> key = await keyManager.getOrCreateDayKey();
    final String plain = jsonEncode(<String, dynamic>{
      // Şifreli zarfın içi de v120 yedek biçiminde tutulur; _loadExtras
      // aynı BackupCodec doğrulamasını uygular.
      'format': 'memoria-full',
      'version': 1,
      'entries': <String, dynamic>{},
      'drafts': _drafts.map(
        (String date, DraftModel draft) =>
            MapEntry<String, dynamic>(date, draft.toJson()),
      ),
      'trash': _trash.map((TrashItem item) => item.toJson()).toList(),
    });
    final SealedDay sealed = await _cipher.seal(
      dateKey: CryptoConstants.extrasAad,
      plainText: plain,
      key: key,
      provider: CryptoConstants.androidProvider,
    );
    await dayStore.setMeta(
      _extrasKey,
      jsonEncode(<String, dynamic>{
        'version': CryptoConstants.extrasEnvelopeVersion,
        'sealed': sealed.toJson(),
      }),
    );
    _extrasNeedReencrypt = false;
  }

  void _emit() {
    if (!_controller.isClosed) _controller.add(_copy(_cache));
  }

  static JournalEntries _copy(JournalEntries source) =>
      <String, List<JournalEntry>>{
        for (final MapEntry<String, List<JournalEntry>> item in source.entries)
          item.key: List<JournalEntry>.from(item.value),
      };
}
