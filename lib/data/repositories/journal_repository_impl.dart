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
import '../datasources/journal_photos.dart';
import '../models/backup_model.dart';
import '../models/day_record.dart';
import '../models/journal_entry.dart';

/// [JournalRepository] yerel şifreli SQLite uygulaması.
///
/// Günler AES-GCM ile saklanır (AAD = dateKey); taslak/çöp extras'ı da aynı
/// anahtarla, sabit AAD token'ı ile şifrelenir. Bozuk bir gün kaydı atlanır ama
/// veritabanından silinmez. Yükleme tek bir in-flight future ile paylaşılır;
/// hiçbir yazma işlemi yükleme bitmeden cache'i değiştiremez.
class JournalRepositoryImpl
    implements
        AtomicJournalRepository,
        DraftJournalRepository,
        RecoverableJournalRepository,
        PhotoJournalRepository {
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
  Future<void> _loadMutex = Future<void>.value();

  /// v1 düz metin extras okunduysa sonraki yazmada şifreli zarfı yaz.
  bool _extrasNeedReencrypt = false;
  Future<void> _writeQueue = Future<void>.value();
  final Set<String> _unreadableDates = <String>{};
  bool _extrasUnreadable = false;
  List<int>? _loadedKey;
  @override
  Set<String> get unreadableDates => Set<String>.unmodifiable(_unreadableDates);
  @override
  bool get hasUnreadableExtras => _extrasUnreadable;

  @override
  Future<void> reload() => _serialize(() async {
    final Future<void>? active = _loadFuture;
    if (active != null) {
      try {
        await active;
      } on Object {
        // Önceki başarısız yüklemenin bitmesini beklemek yeterli.
      }
    }
    _loadFuture = null;
    await _ensureLoaded();
  });

  @override
  Future<String> exportEncryptedRecovery() => _serialize(() async {
    final DayStore store = dayStore;
    final StringBuffer output = StringBuffer(
      '{"format":"memoria-device-recovery","version":${store is LargeJournalStore ? 2 : 1},"deviceKeyRequired":true,',
    );
    output.write(
      '"createdAt":${jsonEncode(DateTime.now().toUtc().toIso8601String())},"days":{',
    );
    final Stream<DayRecord> days = store is LargeJournalStore
        ? store.scanDays()
        : Stream<DayRecord>.fromIterable((await store.readAllDays()).values);
    bool first = true;
    await for (final DayRecord day in days) {
      output.write(
        '${first ? '' : ','}${jsonEncode(day.dateKey)}:${jsonEncode(day.toJson())}',
      );
      first = false;
    }
    if (store is LargeJournalStore) {
      output.write('},"photos":{');
      first = true;
      await for (final MapEntry<String, SealedDay> photo
          in store.scanPhotos()) {
        output.write(
          '${first ? '' : ','}${jsonEncode(photo.key)}:${jsonEncode(photo.value.toJson())}',
        );
        first = false;
      }
    }
    output.write('},"extras":${jsonEncode(await store.getMeta(_extrasKey))}}');
    return output.toString();
  });

  Future<T> _serialize<T>(Future<T> Function() operation) {
    final Future<T> pending = _writeQueue.then((_) => operation());
    // A failed write must not poison all subsequent operations.
    _writeQueue = pending.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return pending;
  }

  @override
  Stream<JournalEntries> watchAll() {
    late final StreamController<JournalEntries> output;
    StreamSubscription<JournalEntries>? subscription;
    bool cancelled = false;
    output = StreamController<JournalEntries>(
      onListen: () async {
        try {
          await _writeQueue;
          await _ensureLoaded();
          if (cancelled) return;
          // Attach before publishing the initial snapshot so a write cannot
          // fall between the snapshot and the broadcast subscription.
          subscription = _controller.stream.listen(
            output.add,
            onError: output.addError,
            onDone: output.close,
          );
          output.add(_copy(_cache));
        } on Object catch (error, stack) {
          if (!cancelled) {
            output.addError(error, stack);
            unawaited(output.close());
          }
        }
      },
      onCancel: () async {
        cancelled = true;
        await subscription?.cancel();
      },
    );
    return output.stream;
  }

  @override
  Future<JournalEntries> snapshot() async {
    await _writeQueue;
    await _ensureLoaded();
    return _copy(_cache);
  }

  @override
  Future<void> upsertDay(String dateKey, List<JournalEntry> entries) {
    final List<JournalEntry> copy = List<JournalEntry>.from(entries);
    return _serialize(() async {
      await _ensureLoaded();
      await _upsertDay(dateKey, copy);
    });
  }

  @override
  Future<void> saveEntry(String dateKey, JournalEntry entry) =>
      _serialize(() async {
        await _ensureLoaded();
        final List<JournalEntry> entries = List<JournalEntry>.from(
          _cache[dateKey] ?? <JournalEntry>[],
        );
        final int index = entries.indexWhere(
          (JournalEntry item) => item.id == entry.id,
        );
        if (index < 0) {
          entries.add(entry);
        } else {
          entries[index] = entry;
        }
        entries.sort(
          (JournalEntry a, JournalEntry b) => a.time.compareTo(b.time),
        );
        await _upsertDay(dateKey, entries);
      });

  Future<void> _upsertDay(String dateKey, List<JournalEntry> entries) async {
    if (!BackupCodec.validDateKey(dateKey)) {
      throw ArgumentError.value(dateKey, 'dateKey', 'Invalid date key');
    }
    // Load tamamlanmadan cache'e yazma yapılmaz; aksi halde in-flight load
    // yeni değeri eski anlık görüntüyle ezebilir.
    if (_unreadableDates.contains(dateKey)) {
      throw const BackupException('UNREADABLE_DAY_PROTECTED');
    }
    if (entries.isEmpty) {
      await dayStore.deleteDay(dateKey);
      _cache.remove(dateKey);
    } else {
      _cache[dateKey] = List<JournalEntry>.unmodifiable(
        await _writeDay(dateKey, entries),
      );
    }
    _emit();
  }

  @override
  Future<void> deleteEntry(String dateKey, String entryId) => _serialize(
    () async {
      await _ensureLoaded();
      final List<JournalEntry> remaining = (_cache[dateKey] ?? <JournalEntry>[])
          .where((JournalEntry entry) => entry.id != entryId)
          .toList();
      await _upsertDay(dateKey, remaining);
    },
  );

  @override
  Future<JournalDraft?> latestDraft() => _serialize(() async {
    await _ensureLoaded();
    if (_extrasUnreadable) return null;
    for (final item in _drafts.entries.toList().reversed) {
      final DraftModel draft = item.value;
      if (draft.text.isEmpty &&
          draft.image == null &&
          draft.editingEntry == null) {
        continue;
      }
      final List<JournalEntry> day = _cache[item.key] ?? const <JournalEntry>[];
      if (draft.editingEntry != null) {
        final JournalEntry? entry = day
            .where((entry) => entry.id == draft.editingEntry!.id)
            .firstOrNull;
        if (entry != null &&
            entry.text == draft.text.trim() &&
            await _matchesDraftImage(entry.image, draft.image)) {
          continue;
        }
      } else if (draft.entryId != null &&
          _cache.values.any((entries) {
            return entries.any((entry) => entry.id == draft.entryId);
          })) {
        continue;
      }
      return (dateKey: item.key, draft: draft);
    }
    return null;
  });

  @override
  Future<void> storeDraft(String dateKey, DraftModel draft) =>
      _serialize(() async {
        await _ensureLoaded();
        final JournalEntry? editing = draft.editingEntry;
        final JournalEntry? portableEditing = editing == null
            ? null
            : await _resolveEntry(editing);
        final String? image = draft.image;
        final DraftModel portableDraft = DraftModel(
          text: draft.text,
          image: image == editing?.image
              ? portableEditing?.image
              : image == null
              ? null
              : await resolvePhoto(image),
          editingEntry: portableEditing,
          entryId: draft.entryId,
        );
        BackupCodec.validateDraft(dateKey, portableDraft.toJson());
        final next = Map<String, DraftModel>.of(_drafts)..remove(dateKey);
        next[dateKey] = portableDraft;
        await _replaceDrafts(next);
      });

  @override
  Future<void> clearDraft(String dateKey, {required String? entryId}) =>
      _serialize(() async {
        await _ensureLoaded();
        final DraftModel? existing = _drafts[dateKey];
        if (existing == null || existing.entryId != entryId) return;
        await _replaceDrafts(
          Map<String, DraftModel>.of(_drafts)..remove(dateKey),
        );
      });

  Future<bool> _matchesDraftImage(String? image, String? draftImage) async {
    if (image == draftImage) return true;
    if (image == null || draftImage == null) return false;
    try {
      return await resolvePhoto(image) == draftImage;
    } on Object {
      return false;
    }
  }

  Future<void> _replaceDrafts(Map<String, DraftModel> next) async {
    if (_extrasUnreadable) {
      throw const BackupException('UNREADABLE_EXTRAS_PROTECTED');
    }
    final List<int> key = await _existingKey();
    await dayStore.setMeta(_extrasKey, await _sealExtras(key, next, _trash));
    _drafts = next;
    _extrasNeedReencrypt = false;
  }

  @override
  Future<BackupResult> exportBackup() => _serialize(() async {
    await _ensureLoaded();
    if (_unreadableDates.isNotEmpty || _extrasUnreadable) {
      throw const BackupException('PARTIAL_BACKUP');
    }
    final StringBuffer output = StringBuffer();
    int bytes = 0;
    int entries = 0;
    void append(String part) {
      bytes += BackupCodec.utf8Size(part);
      if (bytes > BackupCodec.maxBytes) throw const BackupTooLargeException();
      output.write(part);
    }

    append('{"format":"memoria-full","version":1,"entries":{');
    bool first = true;
    for (final MapEntry<String, List<JournalEntry>> day in _cache.entries) {
      append(first ? '' : ',');
      append(jsonEncode(day.key));
      append(':[');
      first = false;
      for (int i = 0; i < day.value.length; i++) {
        if (i > 0) append(',');
        final JournalEntry entry = await _resolveEntry(day.value[i]);
        append(jsonEncode(entry.toJson()));
        entries++;
      }
      append(']');
    }
    append('},"drafts":');
    append(
      jsonEncode(_drafts.map((key, value) => MapEntry(key, value.toJson()))),
    );
    append(',"trash":');
    append(jsonEncode(_trash.map((item) => item.toJson()).toList()));
    append('}');
    return BackupResult(
      content: output.toString(),
      days: _cache.length,
      entries: entries,
    );
  });

  @override
  Future<ImportSummary> importBackup(String content) => _serialize(() async {
    await _ensureLoaded();
    final BackupModel incoming = BackupCodec.decode(content);
    if (_extrasUnreadable) {
      throw const BackupException('UNREADABLE_EXTRAS_PROTECTED');
    }
    if (incoming.entries.keys.any(_unreadableDates.contains)) {
      throw const BackupException('UNREADABLE_DAY_PROTECTED');
    }
    final List<int> key = await _existingKey();
    final DayStore store = dayStore;
    final JournalEntries incomingDays = <String, List<JournalEntry>>{};
    // Bu içe aktarımda yeni yazılan fotoğraf kimlikleri; birleştirme sırasında
    // düşen girdilerin fotoğraflarını işlem sonunda temizlemek için izlenir.
    final Set<String> importedPhotoIds = <String>{};
    for (final MapEntry<String, List<JournalEntry>> day
        in incoming.entries.entries) {
      if (store is LargeJournalStore) {
        final PreparedPhotoDay prepared = await JournalPhotos.prepare(
          day.value,
          store,
          key,
        );
        await store.storePhotos(prepared.photos);
        importedPhotoIds.addAll(prepared.photos.keys);
        incomingDays[day.key] = prepared.entries;
      } else {
        incomingDays[day.key] = day.value;
      }
    }
    final MergeResult merged = BackupCodec.mergeFull(
      <String, List<JournalEntry>>{
        for (final String date in incomingDays.keys)
          if (_cache.containsKey(date)) date: _cache[date]!,
      },
      _drafts,
      _trash,
      BackupModel(
        format: incoming.format,
        version: incoming.version,
        entries: incomingDays,
        drafts: incoming.drafts,
        trash: incoming.trash,
      ),
    );
    final Map<String, DayRecord> records = <String, DayRecord>{};
    for (final MapEntry<String, List<JournalEntry>> item
        in merged.entries.entries) {
      final SealedDay sealed = await _cipher.seal(
        dateKey: item.key,
        plainText: jsonEncode(
          item.value.map((JournalEntry e) => e.toJson()).toList(),
        ),
        key: key,
        provider: CryptoConstants.androidProvider,
      );
      records[item.key] = DayRecord.fromSealed(item.key, sealed);
    }
    final String extras = await _sealExtras(key, merged.drafts, merged.trash);
    if (store is! TransactionalDayStore) {
      throw const BackupException('ATOMIC_IMPORT_UNAVAILABLE');
    }
    try {
      await store.commitDays(records, <String, String>{_extrasKey: extras});
    } on Object {
      // Gün kayıtları commit edilmedi; yeni yazılan fotoğraflar artık hiçbir
      // girdiden işaret edilmiyor. Temizlik en iyi çabadır, asıl hatayı gizlemez.
      if (importedPhotoIds.isNotEmpty && store is LargeJournalStore) {
        try {
          await store.deletePhotos(importedPhotoIds);
        } on Object {
          // Orijinal commit hatası korunur; temizlik başarısızlığı önemsizdir.
        }
      }
      rethrow;
    }
    if (importedPhotoIds.isNotEmpty && store is LargeJournalStore) {
      final Set<String> referenced = <String>{};
      for (final List<JournalEntry> day in merged.entries.values) {
        for (final JournalEntry entry in day) {
          final String? image = entry.image;
          if (image != null && JournalPhotos.isReference(image)) {
            referenced.add(JournalPhotos.photoId(image));
          }
        }
      }
      final Set<String> orphans = importedPhotoIds.difference(referenced);
      if (orphans.isNotEmpty) await store.deletePhotos(orphans);
    }
    _cache.addAll(
      merged.entries.map(
        (date, entries) =>
            MapEntry(date, List<JournalEntry>.unmodifiable(entries)),
      ),
    );
    _drafts = merged.drafts;
    _trash = merged.trash;
    _extrasNeedReencrypt = false;
    _emit();

    return ImportSummary(
      days: incoming.entries.length,
      added: merged.count,
      duplicates: merged.duplicates,
      conflicts: merged.conflicts,
      draftConflicts: merged.draftConflicts,
    );
  });

  @override
  Future<void> close() async {
    await _writeQueue;
    if (!_controller.isClosed) await _controller.close();
  }

  // ------------------------------------------------------------------ inner

  /// Aynı yüklemeyi birden çok aboneliğe/çağrıya paylaştırır ve `_loadMutex`
  /// üzerinden seri hâle getirir; böylece iki yükleme `_cache`'i ezemez.
  Future<void> _ensureLoaded() {
    final Future<void>? pending = _loadFuture;
    if (pending != null) return pending;
    final Future<void> loading = _loadMutex.then((_) => _load());
    _loadMutex = loading.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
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
    final DayStore store = dayStore;
    final Map<String, DayRecord>? days = store is LargeJournalStore
        ? null
        : await store.readAllDays();
    final String? extras = await dayStore.getMeta(_extrasKey);
    if (existingKey == null &&
        (_extrasRequireExistingKey(extras) ||
            (store is LargeJournalStore
                ? await store.hasDays()
                : days!.isNotEmpty))) {
      throw const DayKeyMissingException();
    }
    final List<int> key = existingKey ?? await keyManager.getOrCreateDayKey();
    _loadedKey = List<int>.from(key, growable: false);

    final JournalEntries entries = <String, List<JournalEntry>>{};
    _unreadableDates.clear();
    var unreadableDays = 0;
    final Stream<DayRecord> rows = store is LargeJournalStore
        ? store.scanDays()
        : Stream<DayRecord>.fromIterable(days!.values);
    await for (final DayRecord item in rows) {
      if (!BackupCodec.validDateKey(item.dateKey)) {
        _unreadableDates.add(item.dateKey);
        continue;
      }
      try {
        final String plain = await _cipher.open(
          dateKey: item.dateKey,
          sealed: item.sealed,
          key: key,
        );
        final List<JournalEntry> notes = store is LargeJournalStore
            ? JournalPhotos.decodeDay(item.dateKey, plain)
            : BackupCodec.decodeDayEntries(item.dateKey, plain);
        final List<JournalEntry> indexed =
            store is LargeJournalStore &&
                notes.any(
                  (entry) =>
                      entry.image != null &&
                      !JournalPhotos.isReference(entry.image!),
                )
            ? await _writeDay(item.dateKey, notes)
            : notes;
        entries[item.dateKey] = List<JournalEntry>.unmodifiable(indexed);
      } on Object catch (error, stack) {
        // Bozuk kayıt atlanır; veritabanında bırakılır. Not içeriği loglanmaz.
        // `on Object` bilinçlidir: bozuk IV gibi ArgumentError'lar da Error
        // olduğu için `on Exception` ile yakalanmaz ve tüm yüklemeyi iptal
        // ederdi.
        unreadableDays++;
        _unreadableDates.add(item.dateKey);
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

  static bool _extrasRequireExistingKey(String? raw) {
    if (raw == null || raw.isEmpty) return false;
    try {
      final Object? value = jsonDecode(raw);
      // Only the recognized plaintext format can be upgraded with a new key.
      return value is! Map ||
          value.containsKey('sealed') ||
          (value.containsKey('version') && value['version'] != 1) ||
          value['drafts'] is! Map ||
          value['trash'] is! List;
    } on FormatException {
      return true;
    }
  }

  Future<void> _loadExtras(List<int> key) async {
    _extrasUnreadable = false;
    final String? raw = await dayStore.getMeta(_extrasKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) throw const FormatException('Invalid extras');

      final Object? rawSealed = decoded['sealed'];
      final Map? envelope = rawSealed is Map ? rawSealed : null;
      final bool hasEnvelope =
          envelope != null &&
          (decoded['version'] as num?)?.toInt() ==
              CryptoConstants.extrasEnvelopeVersion;

      final String plain;
      if (envelope != null && hasEnvelope) {
        plain = await _cipher.open(
          dateKey: CryptoConstants.extrasAad,
          sealed: SealedDay.fromJson(envelope.cast<String, dynamic>()),
          key: key,
        );
      } else if (!decoded.containsKey('sealed') &&
          (!decoded.containsKey('version') || decoded['version'] == 1)) {
        // v1 düz metin: geriye uyumluluk. Sonraki yazmada şifrelenir.
        plain = jsonEncode(<String, dynamic>{
          'format': 'memoria-full',
          'version': 1,
          'entries': <String, dynamic>{},
          'drafts': decoded['drafts'] ?? <String, dynamic>{},
          'trash': decoded['trash'] ?? <dynamic>[],
        });
        _extrasNeedReencrypt = true;
      } else {
        throw const FormatException('Unsupported extras envelope');
      }

      final BackupModel backup = BackupCodec.decode(plain);
      _drafts = backup.drafts;
      _trash = backup.trash;
      if (_extrasNeedReencrypt) await _persistExtras();
    } on Object catch (error, stack) {
      _extrasUnreadable = true;
      // Keep the source intact and block incomplete backups/import overwrites.
      // Malformed base64/nonce can raise Error subclasses; they are data
      // corruption here, not programmer errors.
      AppLogger.warn('journal_extras_decrypt', error, stack);
    }
  }

  Future<List<JournalEntry>> _writeDay(
    String dateKey,
    List<JournalEntry> entries,
  ) async {
    final List<int> key = await _existingKey();
    final DayStore store = dayStore;
    final PreparedPhotoDay? prepared = store is LargeJournalStore
        ? await JournalPhotos.prepare(entries, store, key)
        : null;
    final List<JournalEntry> stored = prepared?.entries ?? entries;
    final String plain = jsonEncode(
      stored.map((JournalEntry entry) => entry.toJson()).toList(),
    );
    final SealedDay sealed = await _cipher.seal(
      dateKey: dateKey,
      plainText: plain,
      key: key,
      provider: CryptoConstants.androidProvider,
    );
    final DayRecord record = DayRecord.fromSealed(dateKey, sealed);
    if (store is LargeJournalStore) {
      await store.writeDayWithPhotos(record, prepared!.photos);
    } else {
      await store.upsertDay(record);
    }
    return stored;
  }

  @override
  Future<String> resolvePhoto(String image) async {
    if (!JournalPhotos.isReference(image)) return image;
    final DayStore store = dayStore;
    if (store is! LargeJournalStore) {
      throw const BackupException('PHOTO_MISSING');
    }
    final String id = JournalPhotos.photoId(image);
    final List<int> key = await _existingKey();
    final SealedDay? photo = await store.readPhoto(id);
    if (photo == null) throw const BackupException('PHOTO_MISSING');
    return _cipher.open(
      dateKey: JournalPhotos.aad(id),
      sealed: photo,
      key: key,
    );
  }

  Future<JournalEntry> _resolveEntry(JournalEntry entry) async =>
      entry.image == null
      ? entry
      : entry.copyWith(image: await resolvePhoto(entry.image!));

  @override
  Future<JournalEntries> materializePhotos(JournalEntries entries) async {
    final JournalEntries result = <String, List<JournalEntry>>{};
    for (final MapEntry<String, List<JournalEntry>> day in entries.entries) {
      result[day.key] = <JournalEntry>[
        for (final JournalEntry entry in day.value) await _resolveEntry(entry),
      ];
    }
    return result;
  }

  Future<void> _persistExtras() async {
    if (_extrasUnreadable) {
      throw const BackupException('UNREADABLE_EXTRAS_PROTECTED');
    }
    final List<int> key = await _existingKey();
    await dayStore.setMeta(_extrasKey, await _sealExtras(key, _drafts, _trash));
    _extrasNeedReencrypt = false;
  }

  Future<String> _sealExtras(
    List<int> key,
    Map<String, DraftModel> drafts,
    List<TrashItem> trash,
  ) async {
    final String plain = BackupCodec.encode(
      const <String, List<JournalEntry>>{},
      drafts: drafts,
      trash: trash,
    );
    final SealedDay sealed = await _cipher.seal(
      dateKey: CryptoConstants.extrasAad,
      plainText: plain,
      key: key,
      provider: CryptoConstants.androidProvider,
    );
    return jsonEncode(<String, dynamic>{
      'version': CryptoConstants.extrasEnvelopeVersion,
      'sealed': sealed.toJson(),
    });
  }

  void _emit() {
    if (!_controller.isClosed) _controller.add(_copy(_cache));
  }

  Future<List<int>> _existingKey() async {
    final List<int>? key = await keyManager.readValidDayKey();
    if (key == null) throw const DayKeyMissingException();
    final List<int>? loaded = _loadedKey;
    if (loaded == null || loaded.length != key.length) {
      throw const DayKeyMissingException();
    }
    int changed = 0;
    for (int i = 0; i < key.length; i++) {
      changed |= key[i] ^ loaded[i];
    }
    if (changed != 0) throw const DayKeyMissingException();
    return key;
  }

  static JournalEntries _copy(JournalEntries source) =>
      <String, List<JournalEntry>>{
        for (final MapEntry<String, List<JournalEntry>> item in source.entries)
          item.key: item.value,
      };
}
