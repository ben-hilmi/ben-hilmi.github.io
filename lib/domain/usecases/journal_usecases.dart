import '../../core/crypto/backup_codec.dart';
import '../../data/models/journal_entry.dart';
import '../repositories/journal_repository.dart';

class SaveEntry {
  const SaveEntry(this._repository);

  final JournalRepository _repository;

  Future<void> call(String dateKey, JournalEntry entry) async {
    if (!BackupCodec.validDateKey(dateKey)) {
      throw ArgumentError.value(dateKey, 'dateKey', 'Invalid date key');
    }
    final JournalRepository repository = _repository;
    if (repository is AtomicJournalRepository) {
      return repository.saveEntry(dateKey, entry);
    }
    final JournalEntries current = await _repository.snapshot();
    final List<JournalEntry> list = <JournalEntry>[...?current[dateKey]];
    final int index = list.indexWhere(
      (JournalEntry item) => item.id == entry.id,
    );
    if (index >= 0) {
      list[index] = entry;
    } else {
      list.add(entry);
    }
    list.sort((JournalEntry a, JournalEntry b) => a.time.compareTo(b.time));
    await _repository.upsertDay(dateKey, list);
  }
}

class DeleteEntry {
  const DeleteEntry(this._repository);

  final JournalRepository _repository;

  Future<void> call(String dateKey, String entryId) =>
      _repository.deleteEntry(dateKey, entryId);
}

class ExportBackup {
  const ExportBackup(this._repository);

  final JournalRepository _repository;

  Future<BackupResult> call() => _repository.exportBackup();
}

class ImportBackup {
  const ImportBackup(this._repository);

  final JournalRepository _repository;

  Future<ImportSummary> call(String content) =>
      _repository.importBackup(content);
}
