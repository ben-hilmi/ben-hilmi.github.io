import 'dart:async';

import '../../../data/models/journal_entry.dart';

sealed class JournalEvent {
  const JournalEvent();
}

final class JournalStarted extends JournalEvent {
  const JournalStarted();
}

final class JournalEntriesReceived extends JournalEvent {
  const JournalEntriesReceived(
    this.entries,
    this.generation, [
    this.revision = 0,
  ]);
  final JournalEntries entries;
  final int generation;
  final int revision;
}

final class JournalReadFailed extends JournalEvent {
  const JournalReadFailed(this.error, this.generation);
  final String error;
  final int generation;
}

final class JournalLanguageChanged extends JournalEvent {
  const JournalLanguageChanged(this.language);

  final String language;
}

final class JournalDateSelected extends JournalEvent {
  const JournalDateSelected(this.dateKey);

  final String dateKey;
}

final class JournalEntrySubmitted extends JournalEvent {
  const JournalEntrySubmitted(this.dateKey, this.entry, {this.completion});
  final Completer<bool>? completion;

  final String dateKey;
  final JournalEntry entry;
}

final class JournalEntryRemoved extends JournalEvent {
  const JournalEntryRemoved(this.dateKey, this.entryId, {this.completion});
  final Completer<bool>? completion;

  final String dateKey;
  final String entryId;
}

/// Vite `useJournalEntryActions.updateEntry`: mevcut notun alanlarını
/// (renk, metin, fotoğraf) günceller. `clearColor` renk seçimini
/// varsayılana döndürür.
final class JournalEntryUpdated extends JournalEvent {
  const JournalEntryUpdated(this.dateKey, this.entry, {this.completion});
  final Completer<bool>? completion;

  final String dateKey;
  final JournalEntry entry;
}

/// Vite `restoreEntry`: silinen notu geri alır (toast "Geri al").
final class JournalEntryRestored extends JournalEvent {
  const JournalEntryRestored(this.dateKey, this.entry);

  final String dateKey;
  final JournalEntry entry;
}

final class JournalBackupImported extends JournalEvent {
  const JournalBackupImported(this.content);

  final String content;
}

final class JournalBackupExported extends JournalEvent {
  const JournalBackupExported();
}
