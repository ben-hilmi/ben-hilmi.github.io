part of '../home_deck.dart';

extension _HomeDeckDrafts on _HomeDeckState {
  Future<void> _restoreDraft() => _draft.restore(
    navigationBlocked: () => _navigationBlocked,
    syncPage: _syncPage,
    selectDateIfNeeded: (String key) {
      final JournalBloc bloc = context.read<JournalBloc>();
      if (bloc.state.selectedDateKey != key) {
        bloc.add(JournalDateSelected(key));
      }
    },
    apply: (HomeDeckRestoredDraft restored) {
      setState(() {
        _composerText = restored.text;
        _pendingImage = restored.image;
        _editingEntry = restored.editingEntry;
        _restoredComposer = true;
        _editToken++;
      });
    },
  );

  void _onComposerDraftTextChanged(String text) {
    setState(() => _composerText = text);
    _draft.queue();
  }

  void _clearComposerImage() {
    setState(() => _pendingImage = null);
    _draft.queue();
  }

  void _cancelComposerEdit() {
    _draft.clear();
    setState(() {
      _editingEntry = null;
      _pendingImage = null;
      _composerText = null;
      _pendingEntryId = null;
      _restoredComposer = false;
    });
  }

  void _queueDraft() => _draft.queue();

  void _flushDraft() => _draft.flush();

  void _clearComposerDraft() => _draft.clear();
}
