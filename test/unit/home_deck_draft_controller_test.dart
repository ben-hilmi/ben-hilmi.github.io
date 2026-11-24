import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/data/models/backup_model.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/domain/repositories/journal_repository.dart';
import 'package:memoria_flutter/presentation/controllers/home/home_deck_draft_controller.dart';

class _FakeDraftRepository implements DraftJournalRepository {
  final List<String> calls = <String>[];
  Completer<void>? gate;
  bool failFirst = false;

  @override
  Future<void> storeDraft(String dateKey, DraftModel draft) async {
    calls.add('store:${draft.text}');
    if (failFirst && calls.length == 1) {
      throw StateError('yazma hatası');
    }
    await gate?.future;
  }

  @override
  Future<void> clearDraft(String dateKey, {required String? entryId}) async {
    calls.add('clear:$entryId');
  }

  @override
  Future<JournalDraft?> latestDraft() async => null;

  @override
  Stream<JournalEntries> watchAll() => const Stream<JournalEntries>.empty();

  @override
  Future<JournalEntries> snapshot() async => <String, List<JournalEntry>>{};

  @override
  Future<void> upsertDay(String dateKey, List<JournalEntry> entries) async {}

  @override
  Future<void> deleteEntry(String dateKey, String entryId) async {}

  @override
  Future<BackupResult> exportBackup() async =>
      const BackupResult(content: '', days: 0, entries: 0);

  @override
  Future<ImportSummary> importBackup(String content) async =>
      const ImportSummary(days: 0, added: 0, duplicates: 0, conflicts: 0);

  @override
  Future<void> close() async {}
}

void main() {
  const String dateKey = '2026-11-24';

  late _FakeDraftRepository repository;
  late String text;
  late int errors;
  late HomeDeckDraftController controller;

  setUp(() {
    repository = _FakeDraftRepository();
    text = 'taslak';
    errors = 0;
    controller = HomeDeckDraftController(
      repository: repository,
      snapshot: () => HomeDeckDraftSnapshot(text: text),
      currentDateKey: () => dateKey,
      isActive: () => true,
      onStorageError: () => errors++,
    );
  });

  tearDown(() => controller.dispose());

  test(
    'flushAndWait debounce u beklemeden yazar ve bitmesini bekler',
    () async {
      final Completer<void> gate = Completer<void>();
      repository.gate = gate;

      controller.queue();
      final Future<void> waiting = controller.flushAndWait();

      await Future<void>.delayed(Duration.zero);
      expect(repository.calls, <String>['store:taslak']);

      bool done = false;
      unawaited(
        waiting.then<void>((_) {
          done = true;
        }),
      );
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);

      gate.complete();
      await waiting;
      expect(done, isTrue);
      expect(errors, 0);
    },
  );

  test('başarısız yazma sonraki taslak yazılarını engellemez', () async {
    repository.failFirst = true;

    controller.queue();
    await controller.flushAndWait();
    expect(errors, 1);

    text = 'ikinci taslak';
    controller.queue();
    await controller.flushAndWait();

    expect(repository.calls, <String>['store:taslak', 'store:ikinci taslak']);
    expect(errors, 1);
  });

  test('temizleme bekleyen yazmadan sonra aynı zincirde çalışır', () async {
    controller.queue();
    final String? entryId = controller.storedEntryId;
    controller.clear();
    await controller.flushAndWait();

    expect(entryId, isNotNull);
    expect(repository.calls, <String>['store:taslak', 'clear:$entryId']);
  });
}
