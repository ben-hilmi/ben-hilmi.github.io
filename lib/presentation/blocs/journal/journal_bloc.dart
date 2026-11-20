import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../data/models/journal_entry.dart';
import '../../../domain/repositories/journal_repository.dart';
import '../../../domain/usecases/journal_usecases.dart';
import 'journal_event.dart';
import 'journal_state.dart';

class JournalBloc extends Bloc<JournalEvent, JournalState> {
  JournalBloc({
    required JournalRepository repository,
    SaveEntry? saveEntry,
    DeleteEntry? deleteEntry,
    ExportBackup? exportBackup,
    ImportBackup? importBackup,
    String language = 'tr',
  })  : _strings = AppStrings(language),
        _repository = repository,
        _saveEntry = saveEntry ?? SaveEntry(repository),
        _deleteEntry = deleteEntry ?? DeleteEntry(repository),
        _exportBackup = exportBackup ?? ExportBackup(repository),
        _importBackup = importBackup ?? ImportBackup(repository),
        super(JournalState.initial()) {
    on<JournalStarted>(_onStarted);
    on<JournalDateSelected>(_onDateSelected);
    on<JournalEntrySubmitted>(_onEntrySubmitted);
    on<JournalEntryUpdated>(_onEntryUpdated);
    on<JournalEntryRemoved>(_onEntryRemoved);
    on<JournalEntryRestored>(_onEntryRestored);
    on<JournalBackupExported>(_onBackupExported);
    on<JournalBackupImported>(_onBackupImported);
  }

  final AppStrings _strings;
  final JournalRepository _repository;
  final SaveEntry _saveEntry;
  final DeleteEntry _deleteEntry;
  final ExportBackup _exportBackup;
  final ImportBackup _importBackup;

  Future<void> _onStarted(
    JournalStarted event,
    Emitter<JournalState> emit,
  ) async {
    emit(state.copyWith(
      status: JournalStatus.loading,
      clearMessage: true,
      clearError: true,
    ));
    try {
      await for (final JournalEntries entries in _repository.watchAll()) {
        emit(state.copyWith(
          status: JournalStatus.ready,
          entries: entries,
          clearError: true,
        ));
      }
    } on Exception catch (error) {
      emit(state.copyWith(
        status: JournalStatus.failure,
        error: error.toString(),
      ));
    }
  }

  void _onDateSelected(
    JournalDateSelected event,
    Emitter<JournalState> emit,
  ) {
    emit(state.copyWith(
      selectedDateKey: event.dateKey,
      clearMessage: true,
    ));
  }

  Future<void> _onEntrySubmitted(
    JournalEntrySubmitted event,
    Emitter<JournalState> emit,
  ) async {
    try {
      await _saveEntry(event.dateKey, event.entry);
      final JournalEntries snapshot = await _repository.snapshot();
      emit(state.copyWith(
        status: JournalStatus.ready,
        entries: snapshot,
        message: _strings.saved,
        clearError: true,
      ));
    } on Exception catch (error) {
      emit(state.copyWith(
        status: JournalStatus.failure,
        error: error.toString(),
      ));
    }
  }

  Future<void> _onEntryUpdated(
    JournalEntryUpdated event,
    Emitter<JournalState> emit,
  ) async {
    try {
      await _saveEntry(event.dateKey, event.entry);
      final JournalEntries snapshot = await _repository.snapshot();
      emit(state.copyWith(
        status: JournalStatus.ready,
        entries: snapshot,
        clearError: true,
      ));
    } on Exception catch (error) {
      emit(state.copyWith(
        status: JournalStatus.failure,
        error: error.toString(),
      ));
    }
  }

  Future<void> _onEntryRestored(
    JournalEntryRestored event,
    Emitter<JournalState> emit,
  ) async {
    try {
      await _saveEntry(event.dateKey, event.entry);
      final JournalEntries snapshot = await _repository.snapshot();
      emit(state.copyWith(
        status: JournalStatus.ready,
        entries: snapshot,
        clearError: true,
      ));
    } on Exception catch (error) {
      emit(state.copyWith(
        status: JournalStatus.failure,
        error: error.toString(),
      ));
    }
  }

  Future<void> _onEntryRemoved(
    JournalEntryRemoved event,
    Emitter<JournalState> emit,
  ) async {
    try {
      await _deleteEntry(event.dateKey, event.entryId);
      final JournalEntries snapshot = await _repository.snapshot();
      emit(state.copyWith(
        status: JournalStatus.ready,
        entries: snapshot,
        clearError: true,
      ));
    } on Exception catch (error) {
      emit(state.copyWith(
        status: JournalStatus.failure,
        error: error.toString(),
      ));
    }
  }

  Future<void> _onBackupExported(
    JournalBackupExported event,
    Emitter<JournalState> emit,
  ) async {
    try {
      final BackupResult result = await _exportBackup();
      emit(state.copyWith(
        status: JournalStatus.ready,
        message: _strings.backupReady(result.days, result.entries),
        clearError: true,
      ));
    } on Exception catch (error) {
      emit(state.copyWith(
        status: JournalStatus.failure,
        error: error.toString(),
      ));
    }
  }

  Future<void> _onBackupImported(
    JournalBackupImported event,
    Emitter<JournalState> emit,
  ) async {
    try {
      final ImportSummary summary = await _importBackup(event.content);
      final JournalEntries snapshot = await _repository.snapshot();
      emit(state.copyWith(
        status: JournalStatus.ready,
        entries: snapshot,
        message: _strings.imported(
          summary.added,
          summary.duplicates,
          summary.conflicts,
        ),
        clearError: true,
      ));
    } on Exception catch (error) {
      emit(state.copyWith(
        status: JournalStatus.failure,
        error: error.toString(),
      ));
    }
  }
}
