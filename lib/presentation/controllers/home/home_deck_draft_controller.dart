// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:uuid/uuid.dart';

import '../../../data/models/backup_model.dart';
import '../../../data/models/journal_entry.dart';
import '../../../domain/repositories/journal_repository.dart';

/// Composer'ın anlık görüntüsü; `HomeDeck` kendi alanlarından üretir.
class HomeDeckDraftSnapshot {
  const HomeDeckDraftSnapshot({
    required this.text,
    this.image,
    this.editingEntry,
  });

  final String? text;
  final String? image;
  final JournalEntry? editingEntry;

  String get effectiveText => text ?? editingEntry?.text ?? '';
}

/// Geri yüklenen taslağın composer'a uygulanacak kısmı.
class HomeDeckRestoredDraft {
  const HomeDeckRestoredDraft({
    required this.text,
    required this.image,
    required this.editingEntry,
  });

  final String text;
  final String? image;
  final JournalEntry? editingEntry;
}

/// Vite `useJournalDraft` davranışını widget'dan bağımsız yönetir.
///
/// 200 ms debounce, revision guard'ı, `entryId` kullanımı ve tek seferlik
/// depolama hatası bildirimi aynen korunur.
class HomeDeckDraftController {
  HomeDeckDraftController({
    required this.repository,
    required this.snapshot,
    required this.currentDateKey,
    required this.isActive,
    required this.onStorageError,
  });

  static const Duration debounce = Duration(milliseconds: 200);

  final DraftJournalRepository? repository;
  final HomeDeckDraftSnapshot Function() snapshot;
  final String Function() currentDateKey;
  final bool Function() isActive;
  final void Function() onStorageError;

  int revision = 0;
  String? dateKey;
  String? storedEntryId;
  String? pendingEntryId;
  Timer? timer;
  bool dirty = false;
  bool errorShown = false;
  Future<void> _pendingWrite = Future<void>.value();
  Future<void>? _lastWrite;

  Future<void> _enqueueWrite(Future<void> Function() action) {
    final Future<void> next = _pendingWrite.then((_) => action());
    _pendingWrite = next.catchError((Object _, StackTrace _) {});
    return next;
  }

  /// Bekleyen debounce'u hemen tetikler ve seri taslak yazımlarının bitmesini bekler.
  ///
  /// Dönen future, yazmanın kendisini değil hata bildirimi de dahil zincirin
  /// tamamını kapsar; böylece arka plana geçerken bildirim kaçırılmaz.
  Future<void> flushAndWait() {
    timer?.cancel();
    timer = null;
    flush();
    return _lastWrite ?? _pendingWrite;
  }

  /// `_submitText` içindeki ilk kayıt öncesi hazırlık.
  void prepareForSubmit() {
    if (dateKey != null && pendingEntryId == null) {
      pendingEntryId = const Uuid().v4();
      dirty = true;
    }
  }

  void queue() {
    if (repository == null) return;
    revision++;
    final HomeDeckDraftSnapshot current = snapshot();
    if (current.effectiveText.isEmpty &&
        current.image == null &&
        current.editingEntry == null) {
      clear();
      pendingEntryId = null;
      return;
    }
    dateKey ??= currentDateKey();
    pendingEntryId ??= const Uuid().v4();
    dirty = true;
    if (timer?.isActive ?? false) return;
    flush();
    timer = Timer(debounce, () {
      timer = null;
      flush();
    });
  }

  void flush() {
    final DraftJournalRepository? repo = repository;
    final String? key = dateKey;
    if (!dirty || repo == null || key == null) return;
    dirty = false;
    final HomeDeckDraftSnapshot current = snapshot();
    final DraftModel draft = DraftModel(
      text: current.effectiveText,
      image: current.image,
      editingEntry: current.editingEntry,
      entryId: pendingEntryId,
    );
    storedEntryId = draft.entryId;
    final int currentRevision = revision;
    final Future<void> write = _enqueueWrite(() => repo.storeDraft(key, draft))
        .catchError((Object error) {
          if (revision == currentRevision && dateKey == key) dirty = true;
          showStorageError();
        });
    _lastWrite = write;
    unawaited(write);
  }

  void clear() {
    timer?.cancel();
    timer = null;
    dirty = false;
    final String? key = dateKey;
    final String? entryId = storedEntryId;
    dateKey = null;
    storedEntryId = null;
    final DraftJournalRepository? repo = repository;
    if (key == null || repo == null) return;
    final Future<void> write =
        _enqueueWrite(() => repo.clearDraft(key, entryId: entryId))
            .catchError((Object error) {
              showStorageError();
            });
    _lastWrite = write;
    unawaited(write);
  }

  void showStorageError() {
    if (!isActive() || errorShown) return;
    errorShown = true;
    onStorageError();
  }

  Future<void> restore({
    required bool Function() navigationBlocked,
    required void Function(String key) syncPage,
    required void Function(String key) selectDateIfNeeded,
    required void Function(HomeDeckRestoredDraft restored) apply,
  }) async {
    final DraftJournalRepository? repo = repository;
    if (repo == null) return;
    final int currentRevision = revision;
    final String openingDate = currentDateKey();
    try {
      final JournalDraft? saved = await repo.latestDraft();
      if (saved == null || !isActive()) return;
      final DraftModel draft = saved.draft;
      final JournalEntry? editing = draft.editingEntry == null
          ? null
          : ((await repo.snapshot())[saved.dateKey] ?? const <JournalEntry>[])
                .where((entry) => entry.id == draft.editingEntry!.id)
                .firstOrNull;
      if (!isActive() ||
          currentRevision != revision ||
          openingDate != currentDateKey() ||
          navigationBlocked()) {
        return;
      }
      syncPage(saved.dateKey);
      selectDateIfNeeded(saved.dateKey);
      dateKey = saved.dateKey;
      storedEntryId = draft.entryId;
      pendingEntryId = draft.entryId;
      apply(
        HomeDeckRestoredDraft(
          text: draft.text,
          image: draft.image,
          editingEntry: editing,
        ),
      );
    } on Object {
      showStorageError();
    }
  }

  void dispose() {
    timer?.cancel();
    timer = null;
  }
}
