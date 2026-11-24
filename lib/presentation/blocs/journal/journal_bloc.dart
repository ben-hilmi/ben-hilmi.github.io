import 'dart:async';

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
  }) : _strings = AppStrings(language),
       _repository = repository,
       _saveEntry = saveEntry ?? SaveEntry(repository),
       _deleteEntry = deleteEntry ?? DeleteEntry(repository),
       _exportBackup = exportBackup ?? ExportBackup(repository),
       _importBackup = importBackup ?? ImportBackup(repository),
       super(JournalState.initial()) {
    on<JournalStarted>(_onStarted);
    on<JournalEntriesReceived>((event, emit) {
      if (event.generation != _readGeneration ||
          event.revision < _stateRevision) {
        return;
      }
      final JournalRepository repository = _repository;
      emit(
        state.copyWith(
          status: JournalStatus.ready,
          entries: event.entries,
          unreadableDays: repository is RecoverableJournalRepository
              ? repository.unreadableDates.length
              : 0,
          unreadableExtras:
              repository is RecoverableJournalRepository &&
              repository.hasUnreadableExtras,
          clearError: true,
        ),
      );
    });
    on<JournalReadFailed>((event, emit) {
      if (event.generation == _readGeneration) {
        emit(state.copyWith(status: JournalStatus.failure, error: event.error));
      }
    });
    on<JournalLanguageChanged>(_onLanguageChanged);
    on<JournalDateSelected>(_onDateSelected);
    on<JournalEntrySubmitted>(_onEntrySubmitted);
    on<JournalEntryUpdated>(_onEntryUpdated);
    on<JournalEntryRemoved>(_onEntryRemoved);
    on<JournalEntryRestored>(_onEntryRestored);
    on<JournalBackupExported>(_onBackupExported);
    on<JournalBackupImported>(_onBackupImported);
  }

  AppStrings _strings;
  final JournalRepository _repository;
  final SaveEntry _saveEntry;
  final DeleteEntry _deleteEntry;
  final ExportBackup _exportBackup;
  final ImportBackup _importBackup;
  StreamSubscription<JournalEntries>? _subscription;
  int _readGeneration = 0;
  int _stateRevision = 0;

  void _onLanguageChanged(
    JournalLanguageChanged event,
    Emitter<JournalState> emit,
  ) {
    _strings = AppStrings(event.language);
  }

  Future<void> _onStarted(
    JournalStarted event,
    Emitter<JournalState> emit,
  ) async {
    emit(
      state.copyWith(
        status: JournalStatus.loading,
        clearMessage: true,
        clearError: true,
      ),
    );
    final int generation = ++_readGeneration;
    await _subscription?.cancel();
    if (isClosed || generation != _readGeneration) return;
    try {
      final JournalRepository repository = _repository;
      if (repository is RecoverableJournalRepository) await repository.reload();
    } on Object catch (error) {
      if (!isClosed && generation == _readGeneration) {
        add(JournalReadFailed(error.toString(), generation));
      }
      return;
    }
    if (isClosed || generation != _readGeneration) return;
    _subscription = _repository.watchAll().listen(
      (JournalEntries entries) {
        if (!isClosed && generation == _readGeneration) {
          add(JournalEntriesReceived(entries, generation, _stateRevision));
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!isClosed && generation == _readGeneration) {
          add(JournalReadFailed(error.toString(), generation));
        }
      },
    );
  }

  @override
  Future<void> close() async {
    ++_readGeneration;
    await _subscription?.cancel();
    await super.close();
  }

  void _onDateSelected(JournalDateSelected event, Emitter<JournalState> emit) {
    emit(state.copyWith(selectedDateKey: event.dateKey, clearMessage: true));
  }

  Future<void> _onEntrySubmitted(
    JournalEntrySubmitted event,
    Emitter<JournalState> emit,
  ) async {
    bool saved = false;
    try {
      await _saveEntry(event.dateKey, event.entry);
      final JournalEntries snapshot = await _repository.snapshot();
      if (!isClosed) {
        _stateRevision++;
        emit(
          state.copyWith(
            status: JournalStatus.ready,
            entries: snapshot,
            message: _strings.saved,
            clearError: true,
          ),
        );
      }
      saved = true;
    } on Object {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: JournalStatus.failure,
            error: _strings.saveError,
          ),
        );
      }
    } finally {
      if (event.completion != null && !event.completion!.isCompleted) {
        event.completion!.complete(saved);
      }
    }
  }

  Future<void> _onEntryUpdated(
    JournalEntryUpdated event,
    Emitter<JournalState> emit,
  ) async {
    bool saved = false;
    try {
      await _saveEntry(event.dateKey, event.entry);
      final JournalEntries snapshot = await _repository.snapshot();
      if (!isClosed) {
        _stateRevision++;
        emit(
          state.copyWith(
            status: JournalStatus.ready,
            entries: snapshot,
            clearError: true,
          ),
        );
      }
      saved = true;
    } on Object {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: JournalStatus.failure,
            error: _strings.saveError,
          ),
        );
      }
    } finally {
      if (event.completion != null && !event.completion!.isCompleted) {
        event.completion!.complete(saved);
      }
    }
  }

  Future<void> _onEntryRestored(
    JournalEntryRestored event,
    Emitter<JournalState> emit,
  ) async {
    try {
      await _saveEntry(event.dateKey, event.entry);
      final JournalEntries snapshot = await _repository.snapshot();
      if (!isClosed) {
        _stateRevision++;
        emit(
          state.copyWith(
            status: JournalStatus.ready,
            entries: snapshot,
            clearError: true,
          ),
        );
      }
    } on Exception catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: JournalStatus.failure,
            error: error.toString(),
          ),
        );
      }
    }
  }

  Future<void> _onEntryRemoved(
    JournalEntryRemoved event,
    Emitter<JournalState> emit,
  ) async {
    bool saved = false;
    try {
      await _deleteEntry(event.dateKey, event.entryId);
      final JournalEntries snapshot = await _repository.snapshot();
      if (!isClosed) {
        _stateRevision++;
        emit(
          state.copyWith(
            status: JournalStatus.ready,
            entries: snapshot,
            clearError: true,
          ),
        );
      }
      saved = true;
    } on Object {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: JournalStatus.failure,
            error: _strings.saveError,
          ),
        );
      }
    } finally {
      if (event.completion != null && !event.completion!.isCompleted) {
        event.completion!.complete(saved);
      }
    }
  }

  Future<void> _onBackupExported(
    JournalBackupExported event,
    Emitter<JournalState> emit,
  ) async {
    try {
      final BackupResult result = await _exportBackup();
      if (!isClosed) {
        emit(
          state.copyWith(
            status: JournalStatus.ready,
            message: _strings.backupReady(result.days, result.entries),
            clearError: true,
          ),
        );
      }
    } on Exception catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: JournalStatus.failure,
            error: error.toString(),
          ),
        );
      }
    }
  }

  Future<void> _onBackupImported(
    JournalBackupImported event,
    Emitter<JournalState> emit,
  ) async {
    try {
      final ImportSummary summary = await _importBackup(event.content);
      final JournalEntries snapshot = await _repository.snapshot();
      if (!isClosed) {
        _stateRevision++;
        emit(
          state.copyWith(
            status: JournalStatus.ready,
            entries: snapshot,
            message: _strings.imported(
              summary.added,
              summary.duplicates,
              summary.conflicts,
            ),
            clearError: true,
          ),
        );
      }
    } on Exception catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: JournalStatus.failure,
            error: error.toString(),
          ),
        );
      }
    }
  }
}
