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
    _deckControlsTimer = Timer(
      const Duration(milliseconds: 500),
      () => _deckControlsVisible.value = true,
    );
  }

  void _syncPage(String key) {
    if (key == _currentPageKey) return;
    _gestures.reset();
    _deckAnimation.stop();
    _deckDrag.value = Offset.zero;
    _restoreDeckControls();
    setState(() => _currentPageKey = key);
    _fullCardAd.refreshDate(key);
  }

  Future<void> _animateDeckTo(Offset target) async {
    if (target == _deckDrag.value || reduceMotion(context)) {
      _deckDrag.value = target;
      return;
    }
    _dragTween = Tween<Offset>(begin: _deckDrag.value, end: target);
    await _deckAnimation
        .animateTo(
          1,
          duration: _HomeDeckState._slideDuration,
          curve: const Cubic(.34, 1.56, .64, 1),
        )
        .orCancel;
  }

  void _onDeckDrag(Offset? offset) {
    if (_deckSettling) return;
    if (offset != null) {
      if (_deckSwipeAxis.value == null && offset != Offset.zero) {
        _hideDeckControls(
          offset.dx != 0 ? SwipeAxis.horizontal : SwipeAxis.vertical,
        );
      }
      _deckAnimation.stop();
      _deckDrag.value = offset;
    } else if (_deckSwipeAxis.value != null) {
      unawaited(_settleDeckSwipe(null, null));
    }
  }

  Future<void> _settleDeckSwipe(
    SwipeAxis? axis,
    SwipeDirection? direction,
  ) async {
    if (_deckSettling) return;
    final bool navigate =
        axis != null && direction != null && !_navigationBlocked;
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

      // The full-card ad may take ownership of a horizontal swipe at release.
      if (axis == SwipeAxis.horizontal && _fullCardAd.gateArmed) {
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
      await _animateDeckTo(travel);
      if (!mounted || _currentPageKey != fromKey || _navigationBlocked) return;

      _gestures.reset();
      setState(() => _currentPageKey = nextKey);
      _fullCardAd.refreshDate(nextKey);
      context.read<JournalBloc>().add(JournalDateSelected(nextKey));
      unawaited(_cadence.onDateChanged(nextKey));
      if (axis == SwipeAxis.horizontal) {
        MemoriaFeedback.swipe();
        MemoriaFeedback.selection();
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

  void _shiftYear(SwipeDirection direction) {
    if (!_navigationBlocked) {
      unawaited(_settleDeckSwipe(SwipeAxis.vertical, direction));
    }
  }

  void _onPointerDown(PointerDownEvent event) {
    if (_composerFocused && !_navigationBlocked) {
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }
    if (!_navigationBlocked &&
        !_deckSettling &&
        _fullCardAd.state.value?.active != true) {
      _gestures.down(event);
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_navigationBlocked && !_deckSettling) _gestures.move(event);
  }

  void _onPointerUp(PointerUpEvent event) => _gestures.up(event);
  void _onPointerCancel(PointerCancelEvent event) => _gestures.cancel(event);
}
