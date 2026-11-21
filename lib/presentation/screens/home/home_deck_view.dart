part of '../home_deck.dart';

extension _HomeDeckView on _HomeDeckState {
  String _yearDateLabel(DateTime date) =>
      '${date.day} ${DateLabels.monthName(date.month, _language)}';

  /// Vite `DateGhostIndicators`: ja/zh `年`, ko `년` soneki.
  String get _yearSuffix => switch (_language) {
    'ja' || 'zh' => '年',
    'ko' => '년',
    _ => '',
  };

  Widget _buildDeck(BuildContext context) {
    return BlocConsumer<JournalBloc, JournalState>(
      listener: (BuildContext context, JournalState state) {
        _syncPage(state.selectedDateKey);
        if (state.status == JournalStatus.ready &&
            !identical(_reminderEntries, state.entries)) {
          _reminderEntries = state.entries;
          _refreshReminders();
          _consumeReminder();
        }
      },
      builder: (BuildContext context, JournalState journal) {
        return BlocBuilder<ThemeBloc, ThemeState>(
          builder: (BuildContext context, ThemeState theme) {
            final ThemeTokens t =
                PresentationPreferences.themePreview.value ?? theme.tokens;
            final AppStrings s = AppStrings(_language);
            final DateTime currentDate = JournalDateUtils.parse(
              _currentPageKey,
            );
            final int prevYear = currentDate.year - 1;
            final int nextYear = currentDate.year + 1;
            final String prevYearDate = _yearDateLabel(
              JournalDateUtils.addYears(currentDate, -1),
            );
            final String nextYearDate = _yearDateLabel(
              JournalDateUtils.addYears(currentDate, 1),
            );

            return Scaffold(
              body: Stack(
                children: <Widget>[
                  // Vite `body` arka planı (tema rengi + glass gradyanı).
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: t.appBg,
                        gradient: t.appBgGradient == null
                            ? null
                            : LinearGradient(
                                colors: t.appBgGradient!,
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                      ),
                    ),
                  ),
                  // Vite `AnimatedBlobs` (z-index 0): arka plan üstü, içerik altı.
                  Positioned.fill(child: MemoriaBlobs(tokens: t)),
                  Column(
                    children: <Widget>[
                      const SafeArea(
                        key: Key('deck_top_safe_area'),
                        bottom: false,
                        child: SizedBox.shrink(),
                      ),
                      // Üst Hayalet Yıl (Örn: 2025)
                      _swipeIndicator(
                        hiddenOn: SwipeAxis.horizontal,
                        child: YearParallax(
                          yearMotion: _deckDrag,
                          factor: DeckCardMotion.yearGhostParallax,
                          past: true,
                          child: GhostYear(
                            year: prevYear,
                            yearSuffix: _yearSuffix,
                            color: t.year.past,
                            glow: t.year.pastGlow,
                            key: const Key('deck_prev_year'),
                            onTap: () => _shiftYear(SwipeDirection.previous),
                            revealProgress: _swipeNudge.progress,
                            revealDateLabel: prevYearDate,
                            revealPast: false,
                            revealColor: t.dateText,
                          ),
                        ),
                      ),
                      // Orta Alan (Gün Kartları)
                      Expanded(
                        child: Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: _onPointerDown,
                          onPointerMove: _onPointerMove,
                          onPointerUp: _onPointerUp,
                          onPointerCancel: _onPointerCancel,
                          child: LayoutBuilder(
                            builder:
                                (
                                  BuildContext context,
                                  BoxConstraints constraints,
                                ) {
                                  final double cardWidth =
                                      MemoriaGeometry.cardWidth(
                                        constraints.maxWidth,
                                      );
                                  final double edge =
                                      math.max<double>(
                                        0,
                                        constraints.maxWidth / 2 -
                                            cardWidth / 2 -
                                            30,
                                      ) -
                                      16;
                                  final bool lightMode =
                                      t.id == 'light' ||
                                      t.id == 'glass' ||
                                      t.id == 'blossom';
                                  final double ghostOpacity = lightMode
                                      ? 0.60
                                      : 0.55;
                                  return Stack(
                                    clipBehavior: Clip.none,
                                    children: <Widget>[
                                      Positioned.fill(
                                        child: _buildCardStage(
                                          currentDate,
                                          t,
                                          journal,
                                          constraints.biggest,
                                          cardWidth,
                                        ),
                                      ),
                                      // 42px gün numarası + 12px kısaltılmış gün.
                                      Positioned(
                                        left: edge,
                                        top: 0,
                                        bottom: 0,
                                        width: 64,
                                        child: IgnorePointer(
                                          child: Center(
                                            child: _swipeIndicator(
                                              hiddenOn: SwipeAxis.vertical,
                                              opacity: ghostOpacity,
                                              child: GhostDayIndicator(
                                                key: const Key(
                                                  'deck_ghost_previous_day',
                                                ),
                                                date: JournalDateUtils.addDays(
                                                  currentDate,
                                                  -1,
                                                ),
                                                language: _language,
                                                tokens: t,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        right: edge,
                                        top: 0,
                                        bottom: 0,
                                        width: 64,
                                        child: IgnorePointer(
                                          child: Center(
                                            child: _swipeIndicator(
                                              hiddenOn: SwipeAxis.vertical,
                                              opacity: ghostOpacity,
                                              child: GhostDayIndicator(
                                                key: const Key(
                                                  'deck_ghost_next_day',
                                                ),
                                                date: JournalDateUtils.addDays(
                                                  currentDate,
                                                  1,
                                                ),
                                                language: _language,
                                                tokens: t,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      // Vite `.day-swipe-preview-hint` (z 61).
                                      if (_dayHintVisible)
                                        DaySwipeHint(
                                          key: const Key('day_swipe_hint'),
                                          tokens: t,
                                          language: _language,
                                        ),
                                      // Vite `FullNativeAdCard` (z 50). Tarih
                                      // yalnızca bu kart kapatılınca işlenir.
                                      if (_fullCardAd.state.value?.active ==
                                              true &&
                                          _activeAdView != null)
                                        FullCardNativeAd(
                                          key: const Key('full_card_ad'),
                                          flow: _fullCardAd.state.value!,
                                          view: _activeAdView!,
                                          tokens: t,
                                          onGesture: _fullCardAd.onGesture,
                                          closeLabel:
                                              _currentAdStyle?.dismissLabel,
                                        ),
                                      // Vite `MorphFab`: mutlak konumlu; akışta
                                      // 48px'lik bir satır bırakmaz.
                                      if (journal.selectedDateKey !=
                                          JournalDateUtils.todayKey())
                                        Positioned(
                                          right: MemoriaGeometry.fabRight,
                                          bottom: MemoriaGeometry.fabBottomGap,
                                          child: DeckControlVisibility(
                                            visible: _deckControlsVisible,
                                            child: MorphFab(
                                              tokens: t,
                                              label: s.todayBtn,
                                              todayWord: s.todayWord,
                                              returnWord: s.returnWord,
                                              dateKey: journal.selectedDateKey,
                                              onTap: _jumpToToday,
                                            ),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                          ),
                        ),
                      ),
                      // Alt Hayalet Yıl (Örn: 2027)
                      _swipeIndicator(
                        hiddenOn: SwipeAxis.horizontal,
                        child: YearParallax(
                          yearMotion: _deckDrag,
                          factor: DeckCardMotion.yearGhostParallax,
                          past: false,
                          child: GhostYear(
                            year: nextYear,
                            yearSuffix: _yearSuffix,
                            color: t.year.future,
                            glow: t.year.futureGlow,
                            key: const Key('deck_next_year'),
                            onTap: () => _shiftYear(SwipeDirection.next),
                            revealProgress: _swipeNudge.progress,
                            revealDateLabel: nextYearDate,
                            revealPast: true,
                            revealColor: t.dateText,
                            compact: true,
                          ),
                        ),
                      ),
                      // Composer Bar
                      ComposerBar(
                        key: const Key('deck_composer_dock'),
                        topPadding: 0,
                        tokens: t,
                        strings: s,
                        onSave: _submitText,
                        keyboardVisible:
                            MediaQuery.viewInsetsOf(context).bottom > 0,
                        dateHint:
                            journal.selectedDateKey ==
                                JournalDateUtils.todayKey()
                            ? null
                            : BackupStrings(_language).dateHint(
                                DateLabels.format(
                                  journal.selectedDateKey,
                                  _language,
                                ),
                              ),
                        editing: _editingEntry != null,
                        onCancelEdit: () => setState(() {
                          _editingEntry = null;
                          _pendingImage = null;
                          _composerText = null;
                          _pendingEntryId = null;
                        }),
                        onTextChanged: (String value) =>
                            setState(() => _composerText = value),
                        onAttachment: _pickImage,
                        onRandomMemory: _handleRandomMemory,
                        image: _pendingImage,
                        onClearImage: () =>
                            setState(() => _pendingImage = null),
                        editToken: _editToken,
                        editText: _composerText ?? _editingEntry?.text,
                        onFocusChanged: (bool focused) {
                          _composerFocused = focused;
                          _swipeNudge.setFocused(focused);
                          _cadence.setKeyboardVisible(focused);
                        },
                        autoFocus: !_guideWillPlay,
                      ),
                      if (journal.message != null && journal.message != s.saved)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            journal.message!,
                            style: TextStyle(
                              color: t.secondaryText,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                  // Vite z-index: toast 10050 → storageNotice 10060.
                  MemoriaToastHost(controller: _toasts, tokens: t),
                  if (journal.status == JournalStatus.failure ||
                      journal.needsRecovery)
                    StorageErrorNotice(
                      backgroundColor: t.cardBgFocus,
                      textColor: t.entryText,
                      buttonColor: t.foreground,
                      shadowColor: t.cardShadow,
                      message: journal.needsRecovery
                          ? '${s.unreadable}\n${s.recoveryHelp}'
                          : (journal.error == s.saveError
                                ? s.saveError
                                : s.loadError),
                      retryLabel: s.retry,
                      onRetry: _retryLoad,
                      recoveryLabel: s.recoveryExport,
                      onRecovery:
                          context.read<JournalRepository>()
                              is RecoverableJournalRepository
                          ? _exportRecovery
                          : null,
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _swipeIndicator({
    required SwipeAxis hiddenOn,
    required Widget child,
    double opacity = 1,
  }) {
    return ValueListenableBuilder<SwipeAxis?>(
      valueListenable: _deckSwipeAxis,
      builder: (context, axis, child) {
        final bool hidden = axis == hiddenOn;
        return IgnorePointer(
          ignoring: hidden,
          child: Opacity(opacity: hidden ? 0 : opacity, child: child),
        );
      },
      child: child,
    );
  }

  Widget _buildCardStage(
    DateTime currentDate,
    ThemeTokens tokens,
    JournalState journal,
    Size stageSize,
    double cardWidth,
  ) {
    final Size cardSize = Size(cardWidth, stageSize.height);
    final Map<DeckCardRole, DateTime> dates = {
      DeckCardRole.previousDay: JournalDateUtils.addDays(currentDate, -1),
      DeckCardRole.nextDay: JournalDateUtils.addDays(currentDate, 1),
      DeckCardRole.previousYear: JournalDateUtils.addYears(currentDate, -1),
      DeckCardRole.nextYear: JournalDateUtils.addYears(currentDate, 1),
      DeckCardRole.current: currentDate,
    };
    return ClipRect(
      key: const Key('deck_card_stage'),
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          for (final date in dates.entries)
            _deckCard(
              date.key,
              JournalDateUtils.key(date.value),
              cardSize,
              stageSize,
              tokens,
              journal,
            ),
        ],
      ),
    );
  }

  Widget _deckCard(
    DeckCardRole role,
    String key,
    Size cardSize,
    Size stageSize,
    ThemeTokens tokens,
    JournalState journal,
  ) {
    final bool focused = role == DeckCardRole.current;
    return SizedBox.fromSize(
      key: ValueKey(key),
      size: cardSize,
      child: AnimatedDeckCard(
        role: role,
        dateKey: key,
        drag: _deckDrag,
        cardSize: cardSize,
        stageSize: stageSize,
        child: IgnorePointer(
          ignoring: _deckSettling,
          child: DayCard(
            dateKey: key,
            entries: journal.entries[key] ?? const <JournalEntry>[],
            tokens: tokens,
            language: _language,
            isFocused: focused,
            controlsVisible: focused
                ? _deckControlsVisible
                : const AlwaysStoppedAnimation<bool>(false),
            animateDeckOpacity: false,
            entriesController: focused ? _entriesController : null,
            onEntriesPointerDown: focused
                ? (event) => _gestures.startOnEntries(event.pointer)
                : null,
            onControlPointerDown: focused
                ? (event) => _gestures.excludePointer(event.pointer)
                : null,
            highlightedEntryId: focused ? _highlightedEntryId : null,
            isNudging: focused && _swipeNudge.isNudging.value,
            nudgeProgress: _swipeNudge.progress,
            onDelete: (entry) => _onDeleteEntry(key, entry),
            onEditEntry: _onEditEntry,
            onColorChanged: (entry, color) =>
                _onColorChanged(key, entry, color),
            onCopyEntry: _onCopyEntry,
            onSettings: _openSettings,
            onCalendar: () => _openCalendar(tokens, key),
            onSearch: () => _openSearch(tokens, journal.entries),
            onToggleTimeline: () => _openTimeline(tokens),
          ),
        ),
      ),
    );
  }
}
