part of '../home_deck.dart';

extension _HomeDeckMotion on _HomeDeckState {
  bool _canScrollEntries(double dy) {
    if (_entriesController.positions.length != 1) return false;
    final ScrollPosition position = _entriesController.position;
    if (!position.hasContentDimensions) return false;
    return dy < 0 ? position.extentAfter > 1 : position.extentBefore > 1;
  }

  void _hideDeckControls(SwipeAxis axis) {
    _deckControlsTimer?.cancel();
    _deckSwipeAxis.value = axis;
    _deckControlsVisible.value = false;
  }

  void _restoreDeckControls() {
    _deckSwipeAxis.value = null;
    _deckControlsTimer?.cancel();
    if (_deckControlsVisible.value) return;
    if (reduceMotion(context)) {
      _deckControlsVisible.value = true;
      return;
    }
    _deckControlsTimer = Timer(
      DeckCardMotion.controlRestoreDelay,
      () => _deckControlsVisible.value = true,
    );
  }

  void _syncPage(String key) {
    if (key == _currentPageKey) return;
    _revealAnchorId = null;
    _revealAnchorDate = null;
    _gestures.reset();
    _deckAnimation.stop();
    _deckDrag.value = Offset.zero;
    _restoreDeckControls();
    setState(() => _currentPageKey = key);
    _fullCardAd.refreshDate(key);
  }

  Future<void> _animateDeckTo(Offset target, {double velocity = 0}) async {
    if (target == _deckDrag.value || reduceMotion(context)) {
      _deckDrag.value = target;
      return;
    }
    final Offset remaining = target - _deckDrag.value;
    final double distance = remaining.dx != 0 ? remaining.dx : remaining.dy;
    _dragTween = Tween<Offset>(begin: _deckDrag.value, end: target);
    await _deckAnimation
        .animateWith(
          SpringSimulation(
            _HomeDeckState._deckSpring,
            0,
            1,
            (velocity / distance).clamp(0, 6),
            tolerance: const Tolerance(distance: .003, velocity: .03),
          ),
        )
        .orCancel;
  }

  void _onDeckDrag(Offset? offset) {
    if (_deckSettling) return;
    if (offset != null && !_navigationBlocked) {
      if (_deckSwipeAxis.value == null && offset != Offset.zero) {
        _hideDeckControls(
          offset.dx != 0 ? SwipeAxis.horizontal : SwipeAxis.vertical,
        );
      }
      _deckAnimation.stop();
      _deckDrag.value = offset;
    } else if (offset == null && _deckSwipeAxis.value != null) {
      unawaited(_settleDeckSwipe(null, null));
    }
  }

  Future<void> _settleDeckSwipe(
    SwipeAxis? axis,
    SwipeDirection? direction, [
    double velocity = 0,
  ]) async {
    if (_deckSettling) return;
    final bool navigate =
        axis != null && direction != null && !_navigationBlocked;
    if (!navigate && axis != null && _navigationBlocked && !_savingEntry) {
      _showBlockedDraft();
      if (_deckDrag.value == Offset.zero) return;
    }
    final String fromKey = _currentPageKey;
    if (axis != null) _hideDeckControls(axis);
    setState(() => _deckSettling = true);
    try {
      _dragTween = null;
      _deckAnimation.value = 0;
      if (!navigate) {
        await _animateDeckTo(Offset.zero);
        return;
      }
      final bool next = direction == SwipeDirection.next;
      final DateTime date = JournalDateUtils.parse(fromKey);
      final DateTime target = axis == SwipeAxis.horizontal
          ? JournalDateUtils.addDays(date, next ? 1 : -1)
          : JournalDateUtils.addYears(date, next ? 1 : -1);
      final String nextKey = JournalDateUtils.key(target);

      // İlk yatay kaydırma kullanıcının gün değiştirme niyetidir; reklam bu
      // jesti asla engellemez. Sonraki kaydırmalarda kadans devrede olabilir.
      if (axis == SwipeAxis.horizontal && !_firstHorizontalSwipeDone) {
        _firstHorizontalSwipeDone = true;
      } else if (axis == SwipeAxis.horizontal && _fullCardAd.gateArmed) {
        final bool intercepted = await _fullCardAd.beforeNavigate(
          axis: 'horizontal',
          direction: next ? 'left' : 'right',
          fromKey: fromKey,
          toKey: nextKey,
        );
        if (!mounted || intercepted || _currentPageKey != fromKey) return;
      }

      final double sign = next ? -1 : 1;
      final Offset travel = axis == SwipeAxis.horizontal
          ? Offset(sign * DeckCardMotion.horizontalTravel, 0)
          : Offset(0, sign * DeckCardMotion.verticalTravel);
      if (axis == SwipeAxis.vertical) MemoriaFeedback.yearTravel();
      await _animateDeckTo(travel, velocity: velocity);
      if (!mounted || _currentPageKey != fromKey || _navigationBlocked) return;

      _gestures.reset();
      _revealAnchorId = null;
      _revealAnchorDate = null;
      setState(() => _currentPageKey = nextKey);
      _fullCardAd.refreshDate(nextKey);
      context.read<JournalBloc>().add(JournalDateSelected(nextKey));
      if (axis == SwipeAxis.horizontal) {
        // `swipe()` zaten selection haptiğini içeriyor; ikinci çağrı
        // cihazda çift titreşime yol açıyordu.
        MemoriaFeedback.swipe();
      }
    } on TickerCanceled {
      // An external jump or disposal superseded this interaction.
    } finally {
      if (mounted) {
        _dragTween = null;
        _deckDrag.value = Offset.zero;
        _restoreDeckControls();
        setState(() => _deckSettling = false);
      }
    }
  }

  void _showBlockedDraft() {
    if ((_composerText ?? '').isNotEmpty ||
        _pendingImage != null ||
        _editingEntry != null) {
      _toasts.show(
        AppStrings(_language).finishDraft,
        type: MemoriaToastType.info,
      );
    }
  }

  void _shiftYear(SwipeDirection direction) =>
      unawaited(_settleDeckSwipe(SwipeAxis.vertical, direction));

  void _onPointerDown(PointerDownEvent event) {
    // Besteci odaklıyken ilk dokunuş klavyeyi kapatır; aynı hareketin
    // kaydırma olarak da sayılması gerekir, aksi hâlde kullanıcı ikinci kez
    // kaydırmak zorunda kalır. `down()` ayrıca child control'lerin koyduğu
    // `excludePointer` işaretini de bu noktada tüketir.
    if (_composerFocused && !_navigationBlocked) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
    if (!_deckSettling && _fullCardAd.state.value?.active != true) {
      _gestures.down(event);
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_deckSettling) _gestures.move(event);
  }

  void _onPointerUp(PointerUpEvent event) => _gestures.up(event);
  void _onPointerCancel(PointerCancelEvent event) => _gestures.cancel(event);
}
