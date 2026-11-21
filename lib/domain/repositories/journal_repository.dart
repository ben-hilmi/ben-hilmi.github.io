import '../../data/models/journal_entry.dart';

class BackupResult {
  const BackupResult({
    required this.content,
    required this.days,
    required this.entries,
  });

  final String content;
  final int days;
  final int entries;
}

class ImportSummary {
  const ImportSummary({
    required this.days,
    required this.added,
    required this.duplicates,
    required this.conflicts,
    this.draftConflicts = 0,
  });

  final int days;
  final int added;
  final int duplicates;
  final int conflicts;
  final int draftConflicts;
}

/// Günlük veri akışının domain sözleşmesi.
///
/// Modeller saf Dart olduğu için domain katmanı Flutter paketlerine bağlı
/// değildir; bağımlılık yönü `presentation → domain ← data` korunur.
abstract interface class JournalRepository {
  Stream<JournalEntries> watchAll();
  Future<JournalEntries> snapshot();
  Future<void> upsertDay(String dateKey, List<JournalEntry> entries);
  Future<void> deleteEntry(String dateKey, String entryId);
  Future<BackupResult> exportBackup();
  Future<ImportSummary> importBackup(String content);
  Future<void> close();
}

/// A single serialized read/modify/write operation, shared with delete/import.
abstract interface class AtomicJournalRepository implements JournalRepository {
  Future<void> saveEntry(String dateKey, JournalEntry entry);
}

abstract interface class RecoverableJournalRepository
    implements JournalRepository {
  Set<String> get unreadableDates;
  bool get hasUnreadableExtras;
  Future<void> reload();

  /// Device-bound encrypted diagnostic copy; never includes the encryption key.
  Future<String> exportEncryptedRecovery();
}

abstract interface class PhotoJournalRepository implements JournalRepository {
  Future<String> resolvePhoto(String image);
  Future<JournalEntries> materializePhotos(JournalEntries entries);
}
