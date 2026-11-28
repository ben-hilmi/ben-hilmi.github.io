part of '../home_deck.dart';

class _DeckViewportClip extends CustomClipper<Rect> {
  const _DeckViewportClip(this.topReveal, this.bottomReveal);

  final double topReveal;
  final double bottomReveal;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, -topReveal, size.width, size.height + bottomReveal);

  @override
  bool shouldReclip(_DeckViewportClip oldClipper) =>
      oldClipper.topReveal != topReveal ||
      oldClipper.bottomReveal != bottomReveal;
}

const double _twoPaneMinWidth = HomeDeckLayout.twoPaneMinWidth;
const double _wideDeckMaxWidth = HomeDeckLayout.wideDeckMaxWidth;
const double _memoryPaneWidth = HomeDeckLayout.memoryPaneWidth;
const double _desktopChromeMinWidth = HomeDeckLayout.desktopChromeMinWidth;
const double _threePaneMaxWidth = HomeDeckLayout.threePaneMaxWidth;

double _deckCardWidth(double availableWidth, bool twoPane) =>
    HomeDeckLayout.cardWidth(availableWidth, twoPane);

extension _HomeDeckView on _HomeDeckState {
  String _yearDateLabel(DateTime date) =>
      HomeDeckLayout.yearDateLabel(date, _language);

  /// Vite `DateGhostIndicators`: ja/zh `年`, ko `년` soneki.
  String get _yearSuffix => HomeDeckLayout.yearSuffix(_language);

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
            // Veri yüklenirken boş defter mesajı gösterilmez; kullanıcı
            // "notlarım kayboldu" sanmasın. Mevcut 7 dil metni kullanılır.
            if (journal.status == JournalStatus.loading) {
              return Scaffold(
                backgroundColor: t.appBg,
                body: Semantics(
                  liveRegion: true,
                  label: s.searchLoading,
                  child: Center(child: _loadingCard(t, s)),
                ),
              );
            }
            final bool blossom = t.id == 'blossom';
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

            final double topYearBandHeight = GhostYear.bandHeight(context);
            final double screenWidth = MediaQuery.sizeOf(context).width;
            final bool twoPane = screenWidth >= _twoPaneMinWidth;
            final bool threePane = HomeDeckLayout.shouldShowMemoryPane(
              screenWidth,
            );
            final bool showChrome = screenWidth >= _desktopChromeMinWidth;

            final Widget deck = Stack(
              children: <Widget>[
                // Vite `body` arka planı (tema rengi + glass gradyanı).
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: blossom ? const Color(0xFFF7CFE2) : t.appBg,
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
                // Yalnızca `glass` temasında kartın arkasına canlı gradyan
                // lekeleri yerleştirilir; `BackdropFilter(blur:16)` bunları
                // kırarak buzlu cam derinliği verir. Diğer temaların v120
                // arka planı birebir korunur (`hasGradient` yalnızca glass'te).
                if (t.hasGradient)
                  Positioned.fill(
                    child: MemoriaBlobs(
                      key: const Key('deck_ambient_blobs'),
                      tokens: t,
                    ),
                  ),
                if (!blossom)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        key: const Key('deck_dock_backdrop'),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              t.cardBgFocus.withValues(alpha: 0),
                              t.cardBgFocus,
                            ],
                            stops: const <double>[.55, .98],
                          ),
                        ),
                      ),
                    ),
                  ),
                Column(
                  children: <Widget>[
                    // Masaüstü üst çubuğu kendi SafeArea'sını sağlar; mobilde
                    // mevcut davranış birebir korunur (golden'lar etkilenmez).
                    if (!showChrome)
                      const SafeArea(
                        key: Key('deck_top_safe_area'),
                        bottom: false,
                        child: SizedBox.shrink(),
                      ),
                    SizedBox(height: topYearBandHeight),
                    // Orta Alan (Gün Kartları)
                    Expanded(
                      child: _deckNavigationSemantics(
                        currentDate,
                        child: Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: _onPointerDown,
                          onPointerMove: _onPointerMove,
                          onPointerUp: _onPointerUp,
                          onPointerCancel: _onPointerCancel,
                          child: LayoutBuilder(
                            builder: (BuildContext context, BoxConstraints constraints) {
                              final double cardWidth = _deckCardWidth(
                                constraints.maxWidth,
                                twoPane,
                              );
                              final double gutter =
                                  (constraints.maxWidth - cardWidth) / 2;
                              final bool compactGhosts = gutter < 40;
                              final double ghostWidth = math.min(gutter, 64);
                              final double edge = gutter - ghostWidth;
                              final bool lightMode =
                                  t.id == 'light' ||
                                  t.id == 'glass' ||
                                  t.id == 'blossom';
                              final double ghostOpacity = lightMode
                                  ? 0.60
                                  : 0.55;
                              // Premium katman: ay sınırı bağlamı ve
                              // anı göstergesi için komşu gün verisi.
                              final DateTime prevGhostDate =
                                  JournalDateUtils.addDays(currentDate, -1);
                              final DateTime nextGhostDate =
                                  JournalDateUtils.addDays(currentDate, 1);
                              final bool prevGhostCrossMonth =
                                  prevGhostDate.month != currentDate.month ||
                                  prevGhostDate.year != currentDate.year;
                              final bool nextGhostCrossMonth =
                                  nextGhostDate.month != currentDate.month ||
                                  nextGhostDate.year != currentDate.year;
                              final int prevGhostEntries =
                                  journal
                                      .entries[JournalDateUtils.key(
                                        prevGhostDate,
                                      )]
                                      ?.length ??
                                  0;
                              final int nextGhostEntries =
                                  journal
                                      .entries[JournalDateUtils.key(
                                        nextGhostDate,
                                      )]
                                      ?.length ??
                                  0;
                              return Stack(
                                clipBehavior: Clip.none,
                                children: <Widget>[
                                  // Yan günler kart destesinin arkasında kalır.
                                  Positioned(
                                    left: edge,
                                    top: 0,
                                    bottom: 0,
                                    width: ghostWidth,
                                    child: IgnorePointer(
                                      child: Center(
                                        child: _animatedGhostDay(
                                          previous: true,
                                          cardWidth: cardWidth,
                                          opacity: ghostOpacity,
                                          builder:
                                              (
                                                BuildContext context,
                                                double highlight,
                                              ) => GhostDayIndicator(
                                                key: const Key(
                                                  'deck_ghost_previous_day',
                                                ),
                                                compact: compactGhosts,
                                                date: prevGhostDate,
                                                language: _language,
                                                tokens: t,
                                                monthContext:
                                                    prevGhostCrossMonth,
                                                entryCount: prevGhostEntries,
                                                highlight: highlight,
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    right: edge,
                                    top: 0,
                                    bottom: 0,
                                    width: ghostWidth,
                                    child: IgnorePointer(
                                      child: Center(
                                        child: _animatedGhostDay(
                                          previous: false,
                                          cardWidth: cardWidth,
                                          opacity: ghostOpacity,
                                          builder:
                                              (
                                                BuildContext context,
                                                double highlight,
                                              ) => GhostDayIndicator(
                                                key: const Key(
                                                  'deck_ghost_next_day',
                                                ),
                                                compact: compactGhosts,
                                                date: nextGhostDate,
                                                language: _language,
                                                tokens: t,
                                                monthContext:
                                                    nextGhostCrossMonth,
                                                entryCount: nextGhostEntries,
                                                highlight: highlight,
                                                // Stagger: geçmiş (sol)
                                                // önce, gelecek (sağ)
                                                // ardından yuvarlanır.
                                                rollLag: MemoriaGeometry
                                                    .ghostRollLag,
                                                fadeTowardRight: true,
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (!_swipeNudge.isNudging.value)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child:
                                            ValueListenableBuilder<SwipeAxis?>(
                                              valueListenable: _deckSwipeAxis,
                                              builder: (context, axis, child) =>
                                                  axis == null
                                                  ? child!
                                                  : const SizedBox.shrink(),
                                              child: Center(
                                                child: SizedBox(
                                                  width: cardWidth,
                                                  height: constraints.maxHeight,
                                                  child: DecoratedBox(
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            MemoriaGeometry
                                                                .cardRadius,
                                                          ),
                                                      boxShadow:
                                                          DayCard.shadows(
                                                            t,
                                                            focused: true,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                      ),
                                    ),
                                  Positioned.fill(
                                    child: _buildCardStage(
                                      context,
                                      currentDate,
                                      t,
                                      journal,
                                      constraints.biggest,
                                      cardWidth,
                                      topYearBandHeight,
                                    ),
                                  ),
                                  if (compactGhosts)
                                    Positioned(
                                      left: 16,
                                      right: 16,
                                      bottom: 12,
                                      child: IgnorePointer(
                                        child: _dragDateHint(currentDate, t),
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
                                  if (_fullCardAd.state.value?.active == true &&
                                      _activeAdView != null)
                                    FullCardNativeAd(
                                      key: const Key('full_card_ad'),
                                      flow: _fullCardAd.state.value!,
                                      view: _activeAdView!,
                                      tokens: t,
                                      onGesture: _fullCardAd.onGesture,
                                      closeLabel: _currentAdStyle?.dismissLabel,
                                      language: _language,
                                    ),
                                  // Vite `MorphFab`: mutlak konumlu; akışta
                                  // 48px'lik bir satır bırakmaz. Kart
                                  // ortalandığı için sağ kenar `gutter`
                                  // kadar içeridedir; tuş kartın içinde
                                  // kalacak şekilde `gutter` + içerki pay
                                  // kadar sağa çekilir. Taslak `fabRight`
                                  // (15px) payı görsel olarak fazla
                                  // bulundu; tuş kenara 6px daha yaklaştırılır.
                                  if (journal.selectedDateKey !=
                                      JournalDateUtils.todayKey())
                                    Positioned(
                                      right:
                                          gutter + MemoriaGeometry.fabRight - 6,
                                      bottom: MemoriaGeometry.fabBottomGap,
                                      child: DeckControlVisibility(
                                        visible: _deckControlsVisible,
                                        child: Listener(
                                          onPointerDown: (event) => _gestures
                                              .excludePointer(event.pointer),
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
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    // Alt Hayalet Yıl (Örn: 2027)
                    _swipeIndicator(
                      hiddenOn: SwipeAxis.horizontal,
                      // Aşağı kaydırmada bu gelecek yıl gizlenir; yukarı
                      // kaydırmada hedef olarak görünür kalır (§9.4).
                      hiddenOnDrag: (Offset drag) =>
                          HomeDeckLayout.hidesGhostYear(drag, past: false),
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
                          dragMotion: _deckDrag,
                          // Kart 59-63% aralığında yukarı çıkar; alt banttaki
                          // gelecek yıl etiketi bu pencerede açılır.
                          revealPast: false,
                          revealColor: t.dateText,
                          highlightColor: t.highlight,
                          // Stagger: üst banttaki geçmiş yıl önce yuvarlanır,
                          // alttaki gelecek yıl ardından gelir.
                          rollLag: MemoriaGeometry.ghostRollLag,
                        ),
                      ),
                    ),
                    // Composer Bar
                    ComposerBar(
                      key: const Key('deck_composer_dock'),
                      maxWidth: twoPane ? _wideDeckMaxWidth : 460,
                      focusNode: _composerFocus,
                      topPadding: 0,
                      floating: true,
                      tokens: t,
                      strings: s,
                      onSave: _submitText,
                      keyboardVisible:
                          MediaQuery.viewInsetsOf(context).bottom > 0,
                      dateHint:
                          journal.selectedDateKey == JournalDateUtils.todayKey()
                          ? null
                          : BackupStrings(_language).dateHint(
                              DateLabels.longDate(
                                JournalDateUtils.parse(journal.selectedDateKey),
                                _language,
                              ),
                            ),
                      editing: _editingEntry != null,
                      onCancelEdit: _cancelComposerEdit,
                      onTextChanged: _onComposerDraftTextChanged,
                      onAttachment: _pickImage,
                      onRandomMemory: _handleRandomMemory,
                      image: _pendingImage,
                      onClearImage: _clearComposerImage,
                      editToken: _editToken,
                      editText: _composerText ?? _editingEntry?.text,
                      onFocusChanged: (bool focused) {
                        _composerFocused = focused;
                        if (!focused) _flushDraft();
                        _swipeNudge.setFocused(focused);
                        _cadence.setKeyboardVisible(focused);
                      },
                      autoFocus: !_guideWillPlay && !_restoredComposer,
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
                Positioned(
                  left: 0,
                  right: 0,
                  top: MediaQuery.paddingOf(context).top,
                  height: topYearBandHeight,
                  child: Center(
                    child: _swipeIndicator(
                      hiddenOn: SwipeAxis.horizontal,
                      // Yukarı kaydırmada bu geçmiş yıl gizlenir; aşağı
                      // kaydırmada hedef olarak görünür kalır (§9.4).
                      hiddenOnDrag: (Offset drag) =>
                          HomeDeckLayout.hidesGhostYear(drag, past: true),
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
                          dragMotion: _deckDrag,
                          // Kart 81-85% aralığında aşağı iner; üst banttaki
                          // geçmiş yıl etiketi bu pencerede açılır.
                          revealPast: true,
                          revealColor: t.dateText,
                          highlightColor: t.highlight,
                        ),
                      ),
                    ),
                  ),
                ),
                // Toast host uygulama kökünde; burada yalnızca depolama
                // uyarısı (daha üst katman) kalır.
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
            );
            return Scaffold(
              backgroundColor: t.appBg,
              body: Column(
                children: <Widget>[
                  if (showChrome) _buildDesktopChrome(t, journal, currentDate),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: threePane ? _threePaneMaxWidth : 1180,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (twoPane && !_focusMode)
                              AnimatedSize(
                                duration: motionDuration(
                                  context,
                                  MemoriaGeometry.successPop,
                                ),
                                curve: smoothOutCurve,
                                alignment: Alignment.centerLeft,
                                child: _buildCalendarPane(journal, t),
                              ),
                            Expanded(
                              key: const Key('home_journal_pane'),
                              child: deck,
                            ),
                            if (threePane && !_focusMode)
                              AnimatedSize(
                                duration: motionDuration(
                                  context,
                                  MemoriaGeometry.successPop,
                                ),
                                curve: smoothOutCurve,
                                alignment: Alignment.centerRight,
                                child: _buildMemoryPane(journal, t),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCalendarPane(JournalState journal, ThemeTokens tokens) {
    final AppStrings strings = AppStrings(_language);
    return SizedBox(
      width: 410,
      child: SafeArea(
        right: false,
        minimum: const EdgeInsets.fromLTRB(18, 22, 8, 16),
        child: SingleChildScrollView(
          key: const Key('home_calendar_pane'),
          primary: false,
          child: Material(
            color: tokens.cardBgFocus,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(MemoriaGeometry.modalRadius),
              side: BorderSide(color: tokens.navBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Semantics(
                container: true,
                label: strings.goToDate,
                child: CalendarModal(
                  key: _calendarPaneKey,
                  selectedDateKey: journal.selectedDateKey,
                  tokens: tokens,
                  language: _language,
                  entries: journal.entries,
                  embedded: true,
                  onSelected: _selectCalendarDate,
                  onToday: () =>
                      _selectCalendarDate(JournalDateUtils.todayKey()),
                  onMonthSummary: () => unawaited(_openTimeline(tokens)),
                  onExportPdf: (month) async {
                    await _exportCalendarMonth(month);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Eski MSIX sürümündeki masaüstü üst çubuğu.
  ///
  /// Düğmeler mevcut akışlara bağlıdır; yeni bir davranış eklenmez. Odak modu
  /// açıkken yan paneller kapanır, üst çubuk ise modu kapatmak için görünür kalır.
  Widget _buildDesktopChrome(
    ThemeTokens t,
    JournalState journal,
    DateTime date,
  ) {
    final AppStrings strings = AppStrings(_language);

    Widget chromeButton(
      String key,
      IconData icon,
      String tooltip,
      VoidCallback onPressed,
    ) => IconButton(
      key: Key(key),
      tooltip: tooltip,
      icon: Icon(icon, size: 20),
      color: t.navigationIcon ?? t.foreground,
      onPressed: onPressed,
    );

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 250,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    AppConstants.appName,
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: t.foreground,
                    ),
                  ),
                  Text(
                    'JOURNAL & NOTE',
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                      color: t.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  chromeButton(
                    'desktop_chrome_settings',
                    Icons.settings_rounded,
                    strings.settings,
                    _openSettings,
                  ),
                  chromeButton(
                    'desktop_chrome_calendar',
                    Icons.calendar_month_rounded,
                    strings.goToDate,
                    () => _openCalendar(t, journal.selectedDateKey),
                  ),
                  chromeButton(
                    'desktop_chrome_search',
                    Icons.search_rounded,
                    strings.searchTitle,
                    () => _openSearch(t, journal.entries),
                  ),
                  chromeButton(
                    'desktop_chrome_timeline',
                    Icons.summarize_rounded,
                    strings.timeline,
                    () => _openTimeline(t),
                  ),
                  const SizedBox(width: MemoriaSpacing.md),
                  Text(
                    '${DateLabels.monthName(date.month, _language)} ${date.year}',
                    style: TextStyle(fontSize: 13, color: t.secondaryText),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 250,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  Text(
                    strings.focusMode,
                    style: TextStyle(fontSize: 12, color: t.secondaryText),
                  ),
                  const SizedBox(width: 8),
                  Switch(
                    key: const Key('desktop_focus_toggle'),
                    value: _focusMode,
                    onChanged: _setFocusMode,
                    activeThumbColor: t.highlight,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Eski MSIX masaüstü düzenindeki sağ panelin Flutter karşılığı.
  ///
  /// Yalnızca çok geniş pencerelerde görünür; seçili günün son notlarını
  /// önizler ve mevcut "rastgele anı" akışını tetikler. Yeni çeviri anahtarı
  /// eklenmez; mevcut 7 dil metinleri kullanılır.
  Widget _buildMemoryPane(JournalState journal, ThemeTokens tokens) {
    final AppStrings strings = AppStrings(_language);
    final String dateKey = journal.selectedDateKey;
    final List<JournalEntry> entries =
        journal.entries[dateKey] ?? const <JournalEntry>[];

    return SizedBox(
      width: _memoryPaneWidth,
      child: SafeArea(
        left: false,
        minimum: const EdgeInsets.fromLTRB(8, 22, 18, 16),
        child: SingleChildScrollView(
          key: const Key('home_memory_pane'),
          primary: false,
          child: Material(
            color: tokens.cardBgFocus,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(MemoriaGeometry.modalRadius),
              side: BorderSide(color: tokens.navBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    strings.randomMemory,
                    style: TextStyle(
                      color: tokens.foreground,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${DateLabels.format(dateKey, _language)} · '
                    '${strings.notesCount(entries.length)}',
                    style: TextStyle(color: tokens.secondaryText, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  if (entries.isEmpty)
                    Text(
                      strings.noEntries,
                      style: TextStyle(
                        color: tokens.secondaryText,
                        fontSize: 13,
                      ),
                    )
                  else
                    for (final JournalEntry entry in entries.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          entry.time == ''
                              ? entry.text
                              : '${entry.time} · ${entry.text}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.entryText,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('home_memory_random'),
                    onPressed: _handleRandomMemory,
                    icon: const Icon(Icons.shuffle_rounded, size: 18),
                    label: Text(strings.randomMemory),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(
                        0,
                        MemoriaGeometry.minimumTouchTarget,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _deckNavigationSemantics(DateTime selected, {required Widget child}) {
    final String action = AppStrings(_language).goToDate;
    String label(DateTime date) =>
        '$action · ${DateLabels.format(JournalDateUtils.key(date), _language)}';
    void navigate(SwipeAxis axis, SwipeDirection direction) =>
        unawaited(_settleDeckSwipe(axis, direction));
    return Semantics(
      container: true,
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        CustomSemanticsAction(
          label: label(JournalDateUtils.addDays(selected, -1)),
        ): () =>
            navigate(SwipeAxis.horizontal, SwipeDirection.previous),
        CustomSemanticsAction(
          label: label(JournalDateUtils.addDays(selected, 1)),
        ): () =>
            navigate(SwipeAxis.horizontal, SwipeDirection.next),
        CustomSemanticsAction(
          label: label(JournalDateUtils.addYears(selected, -1)),
        ): () =>
            navigate(SwipeAxis.vertical, SwipeDirection.previous),
        CustomSemanticsAction(
          label: label(JournalDateUtils.addYears(selected, 1)),
        ): () =>
            navigate(SwipeAxis.vertical, SwipeDirection.next),
      },
      child: child,
    );
  }

  Widget _dragDateHint(DateTime selected, ThemeTokens tokens) {
    return ValueListenableBuilder<Offset>(
      valueListenable: _deckDrag,
      builder: (context, drag, _) {
        if (drag.dx.abs() < 24) return const SizedBox.shrink();
        final DateTime date = JournalDateUtils.addDays(
          selected,
          drag.dx > 0 ? -1 : 1,
        );
        return Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: tokens.cardBgFocus,
              border: Border.all(color: tokens.navBorder),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              child: Text(
                DateLabels.format(JournalDateUtils.key(date), _language),
                style: TextStyle(
                  color: tokens.dateText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        );
      },
    );
  }

  /// Hayalet günü sürüklemeyle canlandırır.
  ///
  /// 2. katman (25.11.2026): ilerleme büyümesiyle hayalet gün `t.highlight`
  /// tonuna geçer ve hafif bir glow kazanır (`highlight` 0..1, renk
  /// `reduceMotion` altında kapanır); ölçek/konum davranışı değişmez.
  Widget _animatedGhostDay({
    required bool previous,
    required double cardWidth,
    required double opacity,
    required Widget Function(BuildContext context, double highlight) builder,
  }) {
    final bool reduced = reduceMotion(context);
    return _swipeIndicator(
      hiddenOn: SwipeAxis.vertical,
      child: ValueListenableBuilder<Offset>(
        valueListenable: _deckDrag,
        builder: (context, drag, _) {
          final double direction = previous ? 1 : -1;
          final double distance = drag.dx * direction;
          if (distance <= 0 || cardWidth <= 0) {
            return Opacity(opacity: opacity, child: builder(context, 0));
          }
          final double progress = distance / cardWidth;
          final double growth = Curves.easeOut.transform(
            (progress / .12).clamp(0.0, 1.0),
          );
          final double fade = Curves.easeInOut.transform(
            ((progress - .20) / .28).clamp(0.0, 1.0),
          );
          final double highlight = reduced ? 0 : growth;
          final double emphasis = reduced
              ? opacity
              : opacity + (.9 - opacity) * growth;
          final Widget indicator = Opacity(
            opacity: emphasis * (1 - fade),
            child: builder(context, highlight),
          );
          if (reduced) return indicator;
          return Transform.translate(
            offset: Offset(direction * 20 * growth, -2 * growth),
            child: Transform.scale(scale: 1 + 1.2 * growth, child: indicator),
          );
        },
      ),
    );
  }

  Widget _swipeIndicator({
    required SwipeAxis hiddenOn,
    required Widget child,
    bool Function(Offset drag)? hiddenOnDrag,
  }) {
    return ValueListenableBuilder<SwipeAxis?>(
      valueListenable: _deckSwipeAxis,
      builder: (BuildContext context, SwipeAxis? axis, Widget? axisChild) {
        if (axis == hiddenOn) {
          return _swipeVisibility(hidden: true, child: axisChild!);
        }
        if (hiddenOnDrag == null) {
          return _swipeVisibility(hidden: false, child: axisChild!);
        }
        return ValueListenableBuilder<Offset>(
          valueListenable: _deckDrag,
          builder: (BuildContext context, Offset drag, Widget? dragChild) =>
              _swipeVisibility(hidden: hiddenOnDrag(drag), child: dragChild!),
          child: axisChild,
        );
      },
      child: child,
    );
  }

  Widget _swipeVisibility({required bool hidden, required Widget child}) =>
      IgnorePointer(
        ignoring: hidden,
        child: Opacity(opacity: hidden ? 0 : 1, child: child),
      );

  /// Soğuk açılışta boş gün kartı yerine gösterilen sade yükleme iskeleti.
  Widget _loadingCard(ThemeTokens t, AppStrings s) {
    return Semantics(
      container: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: MemoriaGeometry.cardMaxWidth,
        ),
        child: Container(
          padding: const EdgeInsets.all(MemoriaGeometry.modalPadding),
          decoration: BoxDecoration(
            color: t.cardBg,
            borderRadius: BorderRadius.circular(MemoriaGeometry.cardRadius),
            border: Border.all(color: t.cardBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.auto_stories_rounded,
                size: 32,
                color: t.highlight.withValues(alpha: .55),
              ),
              const SizedBox(height: MemoriaSpacing.md),
              Text(
                s.searchLoading,
                textAlign: TextAlign.center,
                style: TextStyle(color: t.secondaryText, fontSize: 13),
              ),
              const SizedBox(height: 18),
              for (final double width in <double>[.92, .74, .58])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: MemoriaGeometry.cardMaxWidth * width,
                      height: 12,
                      decoration: BoxDecoration(
                        color: t.accentSoft,
                        borderRadius: BorderRadius.circular(
                          MemoriaGeometry.modalRadiusCompact * .5,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardStage(
    BuildContext context,
    DateTime currentDate,
    ThemeTokens tokens,
    JournalState journal,
    Size stageSize,
    double cardWidth,
    double topReveal,
  ) {
    final double bandHeight = GhostYear.bandHeight(context);
    final double cardExtension = HomeDeckLayout.ghostYearCardExtension(
      bandHeight: bandHeight,
      fontSize: GhostYear.scaledFontSize(context),
    );
    // Küçük yıl rakamlarının bant içinde bıraktığı pay kartın üst/alt kenarına
    // aktarılır; Stack merkezde tuttuğu için iki kenar eşit uzar (§9.3).
    final Size cardSize = Size(cardWidth, stageSize.height + cardExtension * 2);
    final double bottomReveal = bandHeight;
    final Map<DeckCardRole, DateTime> dates = {
      DeckCardRole.previousDay: JournalDateUtils.addDays(currentDate, -1),
      DeckCardRole.nextDay: JournalDateUtils.addDays(currentDate, 1),
      DeckCardRole.previousYear: JournalDateUtils.addYears(currentDate, -1),
      DeckCardRole.nextYear: JournalDateUtils.addYears(currentDate, 1),
      DeckCardRole.current: currentDate,
    };
    return ValueListenableBuilder<SwipeAxis?>(
      valueListenable: _deckSwipeAxis,
      builder: (context, axis, child) {
        final double bottomClip = axis == SwipeAxis.vertical
            ? bottomReveal
            : cardExtension;
        return ClipRect(
          key: const Key('deck_card_stage'),
          clipper: _DeckViewportClip(topReveal, bottomClip),
          child: child,
        );
      },
      // Stack, gelen sıkı sahne kısıtlarıyla sınırlanır; kartın bantlara
      // doğru uzanan `cardExtension` payı ancak Stack sahneden büyük
      // çizilerek verilebilir. OverflowBox ortalar, klip kenarları korur (§9.3).
      child: OverflowBox(
        alignment: Alignment.center,
        minWidth: stageSize.width,
        maxWidth: stageSize.width,
        minHeight: stageSize.height + cardExtension * 2,
        maxHeight: stageSize.height + cardExtension * 2,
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
                topReveal,
                bottomReveal,
                tokens,
                journal,
              ),
          ],
        ),
      ),
    );
  }

  Widget _deckCard(
    DeckCardRole role,
    String key,
    Size cardSize,
    Size stageSize,
    double topReveal,
    double bottomReveal,
    ThemeTokens tokens,
    JournalState journal,
  ) {
    final bool focused = role == DeckCardRole.current;
    final bool nudging = focused && _swipeNudge.isNudging.value;

    return SizedBox.fromSize(
      key: ValueKey(key),
      size: cardSize,
      child: AnimatedDeckCard(
        role: role,
        dateKey: key,
        drag: _deckDrag,
        cardSize: cardSize,
        stageSize: stageSize,
        topReveal: topReveal,
        bottomReveal: bottomReveal,
        hideRestingPreviews: cardSize.width > MemoriaGeometry.cardMaxWidth,
        child: IgnorePointer(
          ignoring: _deckSettling,
          child: DayCard(
            dateKey: key,
            entries: journal.entries[key] ?? const <JournalEntry>[],
            tokens: tokens,
            language: _language,
            isFocused: focused,
            paintShadow: !focused || nudging,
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
            revealEntryId: focused && key == _revealAnchorDate
                ? _revealAnchorId
                : null,
            isNudging: nudging,
            nudgeProgress: _swipeNudge.progress,
            onDelete: (entry) => _onDeleteEntry(key, entry),
            onEditEntry: _onEditEntry,
            onColorChanged: (entry, color) =>
                _onColorChanged(key, entry, color),
            onCopyEntry: _onCopyEntry,
            onCompose: focused ? _composerFocus.requestFocus : null,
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
