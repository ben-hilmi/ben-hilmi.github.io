part of '../home_deck.dart';

extension _HomeDeckDialogs on _HomeDeckState {
  Future<void> _openSearch(ThemeTokens tokens, JournalEntries entries) async {
    if (_navigationBlocked) return;
    final AppStrings s = AppStrings(_language);
    String? entryId;
    final String? picked = await showMemoriaDialog<String>(
      context: context,
      tokens: tokens,
      semanticLabel: s.searchTitle,
      builder: (BuildContext context) => SearchModal(
        entries: entries,
        tokens: tokens,
        strings: s,
        language: _language,
        onSelectedDate: (_) {},
        onSelectedEntry: (_, id) => entryId = id,
        viewState: _searchViewState,
        onViewStateChanged: (value) => _searchViewState = value,
      ),
    );
    if (picked != null && mounted && entryId != null) {
      _revealEntry(picked, entryId!);
    }
  }

  Future<void> _openCalendar(ThemeTokens tokens, String selectedKey) async {
    final BuildContext? pane = _calendarPaneKey.currentContext;
    if (pane != null) {
      await Scrollable.ensureVisible(
        pane,
        duration: motionDuration(context, const Duration(milliseconds: 180)),
      );
      return;
    }
    if (_navigationBlocked) {
      _showBlockedDraft();
      return;
    }
    final JournalBloc bloc = context.read<JournalBloc>();
    final AppStrings s = AppStrings(_language);
    final String? picked = await showMemoriaDialog<String>(
      context: context,
      tokens: tokens,
      semanticLabel: s.goToDate,
      maxWidth: 350,
      alignment: Alignment.center,
      builder: (BuildContext dialogContext) => CalendarModal(
        selectedDateKey: selectedKey,
        tokens: tokens,
        language: _language,
        entries: bloc.state.entries,
        onSelected: (String key) => Navigator.of(dialogContext).pop(key),
        onMonthSummary: () {
          Navigator.of(dialogContext).pop();
          if (mounted) unawaited(_openTimeline(tokens));
        },
        // Vite `handleDownloadPdf`: ay önekini geçir, başarıda modalı kapat
        // ve `completedExport` interstitial fırsatını kaydet.
        onExportPdf: (String monthPrefix) async {
          final bool exported = await _exportCalendarMonth(monthPrefix);
          if (exported && dialogContext.mounted) {
            Navigator.of(dialogContext).pop();
          }
        },
        onToday: () =>
            Navigator.of(dialogContext).pop(JournalDateUtils.todayKey()),
      ),
    );
    if (picked != null && mounted) {
      context.read<JournalBloc>().add(JournalDateSelected(picked));
    }
  }

  void _selectCalendarDate(String dateKey) {
    if (_navigationBlocked) {
      _showBlockedDraft();
      return;
    }
    if (_deckSettling) return;
    context.read<JournalBloc>().add(JournalDateSelected(dateKey));
  }

  Future<bool> _exportCalendarMonth(String monthPrefix) async {
    final PdfExportService pdf = context.read<PdfExportService>();
    final JournalRepository repository = context.read<JournalRepository>();
    final JournalEntries all = context.read<JournalBloc>().state.entries;
    JournalEntries entries = <String, List<JournalEntry>>{
      for (final day in all.entries)
        if (day.key.startsWith(monthPrefix)) day.key: day.value,
    };
    if (repository is PhotoJournalRepository) {
      entries = await repository.materializePhotos(entries);
    }
    final bool exported = await pdf.exportMonth(
      PdfExportRequest.month(
        entries: entries,
        monthPrefix: monthPrefix,
        language: _language,
      ),
    );
    if (mounted && exported) unawaited(_cadence.onInterstitialAction());
    return exported;
  }

  Future<void> _openSettings() async {
    final ThemeTokens tokens = context.read<ThemeBloc>().state.tokens;
    final AppStrings s = AppStrings(_language);
    final String? language = await showMemoriaDialog<String>(
      context: context,
      tokens: tokens,
      watchTokens: (context) =>
          context.select((ThemeBloc bloc) => bloc.state.tokens),
      semanticLabel: s.settings,
      maxWidth: 390,
      builder: (BuildContext context) => SettingsScreen(
        currentLanguage: _language,
        onCadenceAction: () => unawaited(_cadence.onInterstitialAction()),
        onLanguageChanged: (String code) {
          if (mounted) setState(() => _language = code);
          widget.onLanguageChanged?.call(code);
          _refreshReminders();
        },
        onOpenGuide: _openGuide,
      ),
    );
    if (language != null && mounted) {
      if (widget.onLanguageChanged == null) {
        unawaited(
          context.read<PreferencesStore>().write(
            AppConstants.prefLanguage,
            language,
          ),
        );
      }
      setState(() => _language = language);
      unawaited(
        _fullCardAd.setStyle(_adStyle(context.read<ThemeBloc>().state.tokens)),
      );
      widget.onLanguageChanged?.call(language);
    }
  }

  // ---------------------------------------------------------------------------
  // Vite `useOnboardingFlow` — ilk açılış rehberi
  // ---------------------------------------------------------------------------

  /// Vite `useOnboardingFlow` + `AppStandaloneModals`: `memoria_onboarded_v8`
  /// ve legacy anahtar yoksa, uygulama kilitli değilken rehberi gösterir.
  Future<void> _maybeShowOnboarding() async {
    if (!mounted) return;
    try {
      final PreferencesStore prefs = context.read<PreferencesStore>();
      final String? onboarded = await prefs.read(AppConstants.prefOnboardedV8);
      final String? legacy = await prefs.read(AppConstants.prefOnboardedLegacy);
      if (onboarded == 'true' || legacy == 'true') return;
      if (!mounted) return;
      final LockBloc lockBloc = context.read<LockBloc>();
      lock.LockStatus status = lockBloc.state.status;
      if (status == lock.LockStatus.unknown) {
        status = (await lockBloc.stream.firstWhere(
          (lock.LockState s) => s.status != lock.LockStatus.unknown,
        )).status;
      }
      // Vite `AppStandaloneModals.jsx:42` — rehber yalnızca `!isLocked` iken
      // gösterilir; kilitliyken bekleyen route bırakılmaz.
      if (!mounted || status != lock.LockStatus.unlocked) return;
      await _showOnboarding(isReopened: false);
    } catch (_) {
      // Tercihler okunamazsa rehber gösterilmez; günlük engellenmez.
    }
  }

  void _openGuide() {
    MemoriaFeedback.medium();
    unawaited(_showOnboarding(isReopened: true));
  }

  Future<void> _showOnboarding({required bool isReopened}) async {
    if (!mounted) return;
    _swipeNudge.setOnboardingOpen(true);
    final ThemeTokens tokens = context.read<ThemeBloc>().state.tokens;
    final AppStrings strings = AppStrings(_language);
    String? result;
    try {
      result = await showOnboardingModal(
        context: context,
        tokens: tokens,
        strings: strings,
        isReopened: isReopened,
      );
      // Vite `closeOnboarding(promptText, requestNudge)`: hak rehber hâlâ
      // açıkken tüketilir, sonra route kapatılır. Vite besteci varsayılan
      // olarak odaklı olmadığından rehber oynayabilir; Flutter'da açılış
      // odağını geri almamak için burada açıkça kaldırıyoruz.
      _guideWillPlay = _swipeNudge.requestNudge();
      if (_guideWillPlay && mounted) {
        FocusScope.of(context).unfocus();
        _composerFocused = false;
        _swipeNudge.setFocused(false);
        _cadence.setKeyboardVisible(false);
      }
    } finally {
      _swipeNudge.setOnboardingOpen(false);
    }
    if (!mounted) return;
    await _handleOnboardingResult(result, isReopened: isReopened);
  }

  /// Vite `OnboardingModal.handleFinish` + `closeOnboarding`:
  /// - ilk kurulumda tüm `memoria_onboarded*` anahtarları ve 72 saatlik ipucu
  ///   yazılır (yeniden açılışta yazılmaz),
  /// - dönen ilham metni composer'a doldurulup odaklanılır (boş string = yalnız
  ///   odak/ipucu, `null` = hiçbir şey).
  Future<void> _handleOnboardingResult(
    String? promptText, {
    required bool isReopened,
  }) async {
    final PreferencesStore prefs = context.read<PreferencesStore>();
    if (!isReopened) {
      const List<String> onboardedKeys = <String>[
        'memoria_onboarded',
        'memoria_onboarded_v2',
        'memoria_onboarded_v3',
        'memoria_onboarded_v4',
        'memoria_onboarded_v5',
        'memoria_onboarded_v6',
        'memoria_onboarded_v7',
        AppConstants.prefOnboardedV8,
      ];
      for (final String key in onboardedKeys) {
        await prefs.write(key, 'true');
      }
      final int until =
          DateTime.now().millisecondsSinceEpoch +
          AppConstants.dayHintDuration.inMilliseconds;
      await prefs.write(AppConstants.prefDayHintUntil, until.toString());
      await _loadDayHint();
    }
    if (!mounted) return;
    if (promptText != null && !_restoredComposer) {
      setState(() {
        _composerText = promptText.isEmpty ? null : promptText;
        _editingEntry = null;
        _pendingImage = null;
        _editToken++;
      });
      if (promptText.isNotEmpty) _queueDraft();
    }
  }
}
