part of '../home_deck.dart';

extension _HomeDeckDrafts on _HomeDeckState {
  Future<void> _restoreDraft() async {
    final DraftJournalRepository? repository = _draftRepository;
    if (repository == null) return;
    final int revision = _draftRevision;
    final String openingDate = _currentPageKey;
    try {
      final JournalDraft? saved = await repository.latestDraft();
      if (saved == null || !mounted) return;
      final DraftModel draft = saved.draft;
      final JournalEntry? editing = draft.editingEntry == null
          ? null
          : ((await repository.snapshot())[saved.dateKey] ??
                    const <JournalEntry>[])
                .where((entry) => entry.id == draft.editingEntry!.id)
                .firstOrNull;
      if (!mounted ||
          revision != _draftRevision ||
          openingDate != _currentPageKey ||
          _navigationBlocked) {
        return;
      }
      final JournalBloc bloc = context.read<JournalBloc>();
      _syncPage(saved.dateKey);
      if (bloc.state.selectedDateKey != saved.dateKey) {
        bloc.add(JournalDateSelected(saved.dateKey));
      }
      setState(() {
        _draftDateKey = saved.dateKey;
        _draftStoredEntryId = draft.entryId;
        _pendingEntryId = draft.entryId;
        _composerText = draft.text;
        _pendingImage = draft.image;
        _editingEntry = editing;
        _restoredComposer = true;
        _editToken++;
      });
    } on Object {
      _showDraftStorageError();
    }
  }

  void _onComposerDraftTextChanged(String text) {
    setState(() => _composerText = text);
    _queueDraft();
  }

  void _clearComposerImage() {
    setState(() => _pendingImage = null);
    _queueDraft();
  }

  void _cancelComposerEdit() {
    _clearComposerDraft();
    setState(() {
      _editingEntry = null;
      _pendingImage = null;
      _composerText = null;
      _pendingEntryId = null;
      _restoredComposer = false;
    });
  }

  void _queueDraft() {
    if (_draftRepository == null) return;
    _draftRevision++;
    final String text = _composerText ?? _editingEntry?.text ?? '';
    if (text.isEmpty && _pendingImage == null && _editingEntry == null) {
      _clearComposerDraft();
      _pendingEntryId = null;
      return;
    }
    _draftDateKey ??= _currentPageKey;
    _pendingEntryId ??= const Uuid().v4();
    _draftDirty = true;
    if (_draftTimer?.isActive ?? false) return;
    _flushDraft();
    _draftTimer = Timer(const Duration(milliseconds: 200), () {
      _draftTimer = null;
      _flushDraft();
    });
  }

  void _flushDraft() {
    final DraftJournalRepository? repository = _draftRepository;
    final String? dateKey = _draftDateKey;
    if (!_draftDirty || repository == null || dateKey == null) return;
    _draftDirty = false;
    final DraftModel draft = DraftModel(
      text: _composerText ?? _editingEntry?.text ?? '',
      image: _pendingImage,
      editingEntry: _editingEntry,
      entryId: _pendingEntryId,
    );
    _draftStoredEntryId = draft.entryId;
    final int revision = _draftRevision;
    unawaited(
      repository.storeDraft(dateKey, draft).catchError((Object error) {
        if (_draftRevision == revision && _draftDateKey == dateKey) {
          _draftDirty = true;
        }
        _showDraftStorageError();
      }),
    );
  }

  void _clearComposerDraft() {
    _draftTimer?.cancel();
    _draftTimer = null;
    _draftDirty = false;
    final String? dateKey = _draftDateKey;
    final String? entryId = _draftStoredEntryId;
    _draftDateKey = null;
    _draftStoredEntryId = null;
    final DraftJournalRepository? repository = _draftRepository;
    if (dateKey == null || repository == null) return;
    unawaited(
      repository.clearDraft(dateKey, entryId: entryId).catchError((
        Object error,
      ) {
        _showDraftStorageError();
      }),
    );
  }

  void _showDraftStorageError() {
    if (!mounted || _adDisposed || _draftErrorShown) return;
    _draftErrorShown = true;
    _toasts.show(
      AppStrings(_language).draftSaveError,
      type: MemoriaToastType.error,
    );
  }
}
