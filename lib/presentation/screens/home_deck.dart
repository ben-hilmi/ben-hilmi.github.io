import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/i18n/backup_strings.dart';
import '../../core/i18n/timeline_strings.dart';
import '../../core/utils/date_labels.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';
import '../../core/utils/swipe_threshold.dart';
import '../../data/datasources/preferences.dart';
import '../../data/models/journal_entry.dart';
import '../../domain/entities/ad_native.dart';
import '../../domain/repositories/ad_repository.dart';
import '../../domain/repositories/journal_repository.dart';
import '../../domain/services/ad_cadence_engine.dart';
import '../../domain/services/backup_file_service.dart';
import '../../domain/services/full_card_ad_diagnostics.dart';
import '../../domain/services/full_card_ad_flow.dart';
import '../../domain/services/interaction_policy.dart';
import '../../domain/services/pdf_export_service.dart';
import '../../domain/services/review_prompt.dart';
import '../../domain/services/swipe_nudge.dart';
import '../../domain/services/journal_reminders.dart';
import '../../core/utils/presentation_preferences.dart';
import '../blocs/journal/journal_bloc.dart';
import '../blocs/journal/journal_event.dart';
import '../blocs/journal/journal_state.dart';
import '../blocs/lock/lock_bloc.dart';
import '../blocs/lock/lock_state.dart' as lock;
import '../blocs/theme/theme_bloc.dart';
import '../blocs/theme/theme_state.dart';
import '../modals/app_dialog.dart';
import '../modals/calendar_modal.dart';
import '../modals/onboarding_modal.dart';
import '../modals/review_modal.dart';
import '../modals/search_modal.dart';
import '../modals/timeline_modal.dart';
import '../widgets/composer_bar.dart';
import '../widgets/day_card.dart';
import '../widgets/day_swipe_hint.dart';
import '../widgets/full_card_native_ad.dart';
import '../widgets/memoria_blobs.dart';
import '../widgets/memoria_toast.dart';
import '../utils/deck_card_motion.dart';
import '../utils/deck_gesture_tracker.dart';
import '../utils/deck_page_math.dart';
import '../utils/deck_page_physics.dart';
import '../widgets/deck_widgets.dart';
import '../widgets/storage_error_notice.dart';
import 'settings_screen.dart';

/// Ana ekran: yatay gün destesi + dikey hayalet yıl geçişi + timeline modalı.
class HomeDeck extends StatefulWidget {
  const HomeDeck({super.key, this.language = 'tr', this.onLanguageChanged});

  final String language;
  final ValueChanged<String>? onLanguageChanged;

  @override
  State<HomeDeck> createState() => _HomeDeckState();
}

class _HomeDeckState extends State<HomeDeck>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  static const Duration _slideDuration = Duration(milliseconds: 400);

  late PageController _pageController;

  /// `didChangeDependencies` eski kontrolcüyü hemen dispose etmez; PageView
  /// hâlâ ona bağlı olabilir. Bir sonraki frame'e ertelenir ve çift dispose
  /// edilmemesi için takip edilir.
  PageController? _retiredPageController;

  /// Her `setState` sonrası post-frame kuyruğuna yeni callback eklenmesin;
  /// kare başına en fazla bir güncelleme planlanır.
  bool _adBlockedDirty = false;
  bool _adBlockedPostFrameScheduled = false;

  late final AdCadenceEngine _cadence;
  late final FullCardAdFlow _fullCardAd;
  AdNativeStyle? _currentAdStyle;
  StreamSubscription<ThemeState>? _themeSub;
  AdNativeView? _activeAdView;
  String? _activeAdSlot;
  bool _adDisposed = false;

  /// Ham pointer durum makinesi: ipucu kapatma, tam kart engelleme ve yıl kaydırma.
  late final DeckGestureTracker _gestures;
  late final AnimationController _yearMotion;
  bool _yearSettling = false;
  late final MemoriaToastController _toasts;
  late String _language;
  String? _currentPageKey;

  /// Vite `InputBar` akışı: seçilen fotoğraf gönderilene kadar composer'da
  /// bekletilir ve not ile birlikte tek girdi olarak kaydedilir.
  String? _pendingImage;
  bool _pickingImage = false;
  StreamSubscription<ReminderNavigation>? _reminderSub;
  Timer? _reminderTimer;
  JournalEntries? _reminderEntries;
  bool get _navigationBlocked =>
      _savingEntry ||
      _pickingImage ||
      _pendingImage != null ||
      _editingEntry != null ||
      (_composerText ?? '').isNotEmpty;
  void _previewChanged() {
    if (mounted) setState(() {});
  }

  void _refreshReminders() {
    if (!mounted) return;
    if (context.read<JournalBloc>().state.status != JournalStatus.ready) return;
    final lock.LockState privacy = context.read<LockBloc>().state;
    unawaited(
      JournalReminders.instance.configure(
        context.read<JournalBloc>().state.entries,
        _language,
        privacy.mode.value != 'off',
      ),
    );
  }

  void _consumeReminder() {
    if (!mounted ||
        _navigationBlocked ||
        context.read<LockBloc>().state.status != lock.LockStatus.unlocked) {
      return;
    }
    final ReminderNavigation? event = JournalReminders.instance.takePending();
    if (event == null) return;
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
    context.read<JournalBloc>().add(JournalDateSelected(event.dateKey));
    if (event.entryId != null) {
      setState(() => _highlightedEntryId = event.entryId);
      _highlightTimer?.cancel();
      _highlightTimer = Timer(const Duration(seconds: 7), () {
        if (mounted) setState(() => _highlightedEntryId = null);
      });
    }
  }

  Future<void> _afterSaved(bool isNew) async {
    final bool prompted = await JournalReminders.instance
        .requestPermissionAfterSave();
    if (!mounted) return;
    _refreshReminders();
    if (isNew) await _recordNoteAndMaybeReview(allowPrompt: !prompted);
  }

  /// Vite `startEdit`: düzenlenen not ve composer'ı doldurma jetonu.
  JournalEntry? _editingEntry;
  int _editToken = 0;

  /// Vite `useOnboardingFlow`: rehberden gelen ilham metniyle composer'ı
  /// programatik olarak doldurur (`editToken` ile birlikte kullanılır).
  String? _composerText;

  /// Vite `useRandomMemory`: son seçilen id bir sonraki seçimde dışlanır.
  /// `highlightedEntryId` 7 sn sonra otomatik temizlenir.
  String? _lastRandomEntryId;
  String? _highlightedEntryId;
  Timer? _highlightTimer;

  /// Kart genişliği `min(380px, 90vw)` — viewportFraction olarak çevrilir.
  double _viewportFraction = MemoriaGeometry.cardWidthFraction;
  double? _lastViewportWidth;

  /// Vite `JournalDayStage` + `useOnboardingFlow`: ilk rehber kapanışından
  /// sonra 72 saat görünen kaydırma ipucu. Modül düzeyi bayrak gibi, açılış
  /// boyunca bir kez kaydırınca kalıcı olarak kapanır.
  int _dayHintUntil = 0;
  bool _dayHintDismissedThisOpening = false;
  Timer? _dayHintTimer;

  /// LockBloc ilk durumda `unknown` yayınlar; kilit durumu netleştiğinde
  /// reklam engelini yeniden hesaplamak için dinlenir.
  StreamSubscription<lock.LockState>? _lockSub;

  /// Vite `useReviewPrompt`: 5. yeni notta 1200 ms sonra, etkileşim engelleri
  /// yoksa değerlendirme isteği gösterilir.
  Timer? _reviewTimer;
  bool _composerFocused = false;

  /// Vite `useSwipeNudge`: rehber ziyareti başına tek oynatma hakkı.
  late final SwipeNudge _swipeNudge;
  late final AnimationController _nudgeAnimation;
  bool _guideWillPlay = false;

  bool get _dayHintVisible =>
      !_fullCardAd.active &&
      !_swipeNudge.isNudging.value &&
      !_dayHintDismissedThisOpening &&
      _dayHintUntil > 0;

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    if (_adDisposed || !mounted) return;
    _markAdBlockedDirty();
  }

  void _markAdBlockedDirty() {
    if (_adDisposed || _adBlockedDirty) return;
    _adBlockedDirty = true;
    if (_adBlockedPostFrameScheduled) return;
    _adBlockedPostFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _adBlockedPostFrameScheduled = false;
      if (_adDisposed || !mounted) return;
      if (!_adBlockedDirty) return;
      _adBlockedDirty = false;
      _updateAdBlocked();
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _yearMotion = AnimationController.unbounded(vsync: this);
    _nudgeAnimation = AnimationController(
      vsync: this,
      duration: SwipeNudge.duration,
    );
    _nudgeAnimation.addListener(() {
      _swipeNudge.progress.value = _nudgeAnimation.value;
    });
    _swipeNudge = SwipeNudge(
      onStart: () => _nudgeAnimation.forward(from: 0),
      onStop: () => _nudgeAnimation.stop(),
    );
    _swipeNudge.isNudging.addListener(_handleNudgeState);
    _language = widget.language;
    PresentationPreferences.themePreview.addListener(_previewChanged);
    _reminderSub = JournalReminders.instance.opened.listen(
      (_) => _consumeReminder(),
    );
    _reminderTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _refreshReminders(),
    );
    _toasts = MemoriaToastController();
    final PreferencesStore prefs = context.read<PreferencesStore>();
    final AdRepository ads = context.read<AdRepository>();
    _cadence = AdCadenceEngine(ads: ads);
    _fullCardAd = FullCardAdFlow(
      preferences: prefs,
      ads: ads,
      diagnostics: FullCardAdDiagnostics(prefs),
      onCommit: _onFullCardCommit,
    );
    _fullCardAd.state.addListener(_handleFullCardState);
    _gestures = DeckGestureTracker(
      isFullCardArmed: () => _fullCardAd.gateArmed,
      isDayHintVisible: () => _dayHintVisible,
      onUserInteraction: () => _swipeNudge.onUserInteraction(),
      onFullCardIntercept: _interceptFullCardSwipe,
      onDismissDayHint: _dismissDayHint,
      onVerticalSwipe: (direction) => unawaited(_settleYearSwipe(direction)),
      onVerticalDrag: _previewYearDrag,
    );
    _themeSub = context.read<ThemeBloc>().stream.listen((ThemeState state) {
      if (!_adDisposed) {
        unawaited(_fullCardAd.setStyle(_adStyle(state.tokens)));
      }
    });
    _lockSub = context.read<LockBloc>().stream.listen((lock.LockState state) {
      if (mounted && !_adDisposed) {
        _updateAdBlocked();
        unawaited(
          JournalReminders.instance.setPrivacy(state.mode.value != 'off').then((
            _,
          ) {
            if (!mounted) return;
            _refreshReminders();
            _consumeReminder();
          }),
        );
      }
    });
    _currentPageKey = context.read<JournalBloc>().state.selectedDateKey;
    _pageController = PageController(
      initialPage: _indexFor(_currentPageKey!),
      viewportFraction: _viewportFraction,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshReminders();
      _consumeReminder();
      unawaited(_recoverLostImage());
      unawaited(_loadDayHint());
      unawaited(_maybeShowOnboarding());
      unawaited(_initializeFullCardAd());
    });
  }

  AdNativeStyle _adStyle(ThemeTokens t) {
    final AppStrings s = AppStrings(_language);
    final AdNativeStyle style = AdNativeStyle(
      background: t.cardBg.toARGB32(),
      surface: t.cardBgFocus.toARGB32(),
      textPrimary: t.entryText.toARGB32(),
      textSecondary: t.secondaryText.toARGB32(),
      accent: t.accentStrong.toARGB32(),
      accentSoft: t.accentSoft.toARGB32(),
      border: t.extras.cardHeaderBorder.toARGB32(),
      sponsored: s.sponsoredContentLabel,
      dismissLabel: s.close,
    );
    _currentAdStyle = style;
    return style;
  }

  Future<void> _initializeFullCardAd() async {
    if (!mounted) return;
    final ThemeTokens tokens = context.read<ThemeBloc>().state.tokens;
    await _fullCardAd.initialize(
      currentDateKey: _currentPageKey ?? JournalDateUtils.todayKey(),
      style: _adStyle(tokens),
    );
    _updateAdBlocked();
  }

  void _handleNudgeState() {
    if (!mounted || _adDisposed) return;
    _updateAdBlocked();
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshReminders();
      _consumeReminder();
    }
    if (!_adDisposed) {
      _swipeNudge.setHidden(
        state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden ||
            state == AppLifecycleState.detached,
      );
    }
  }

  void _handleFullCardState() {
    if (!mounted || _adDisposed) return;
    final FullCardAdFlowState? flow = _fullCardAd.state.value;
    final AdNativeView? next = flow != null && flow.active
        ? context.read<AdRepository>().acquireNativeView(
            AdNativePlacement.homeNative,
            flow.slotId,
          )
        : null;
    if (next == _activeAdView && flow?.slotId == _activeAdSlot) return;
    setState(() {
      _activeAdView = next;
      _activeAdSlot = flow?.slotId;
    });
  }

  /// Anlık etkileşim durumu tek bir immutable snapshot olarak politika katmanına
  /// verilir. Kararın kendisi saf Dart'ta ve unit test altındadır.
  InteractionSnapshot _interactionSnapshot() => InteractionSnapshot(
    nudging: _swipeNudge.isNudging.value,
    locked: context.read<LockBloc>().state.status != lock.LockStatus.unlocked,
    navigatorCanPop: Navigator.of(context).canPop(),
    composerFocused: _composerFocused,
    pickingImage: _pickingImage,
    submitting: _savingEntry,
    pendingImage: _pendingImage != null,
    editingEntry: _editingEntry != null,
    composerHasText: (_composerText ?? '').isNotEmpty,
  );

  void _updateAdBlocked() {
    if (_adDisposed) return;
    _fullCardAd.setBlocked(InteractionPolicy.adBlocked(_interactionSnapshot()));
  }

  void _onFullCardCommit(String nextKey, String axis) {
    if (!mounted) return;
    _currentPageKey = nextKey;
    _fullCardAd.refreshDate(nextKey);
    context.read<JournalBloc>().add(JournalDateSelected(nextKey));
    unawaited(_cadence.onDateChanged(nextKey));
    final int index = _indexFor(nextKey);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: _slideDuration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _swipeNudge.setReducedMotion(MediaQuery.disableAnimationsOf(context));
    final double width = MediaQuery.sizeOf(context).width;
    if (width <= 0 || width == _lastViewportWidth) return;
    _lastViewportWidth = width;
    final double cardWidth = MemoriaGeometry.cardWidth(width);
    final double fraction = cardWidth / width;
    if ((fraction - _viewportFraction).abs() < 0.001) return;
    final int currentPage = _pageController.hasClients
        ? _pageController.page?.round() ?? _indexFor(_currentPageKey!)
        : _indexFor(_currentPageKey!);
    _viewportFraction = fraction;
    _retirePageController(_pageController);
    _pageController = PageController(
      initialPage: currentPage,
      viewportFraction: fraction,
    );
  }

  void _retirePageController(PageController controller) {
    // Ardışık genişlik değişimlerinde bekleyen eski kontrolcü varsa onu şimdi
    // temizle; post-frame callback kimlik kontrolüyle çift dispose'u önler.
    _retiredPageController?.dispose();
    _retiredPageController = controller;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_adDisposed || !identical(_retiredPageController, controller)) return;
      _retiredPageController = null;
      controller.dispose();
    });
  }

  @override
  void didUpdateWidget(covariant HomeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.language != oldWidget.language) _language = widget.language;
  }

  @override
  void dispose() {
    _adDisposed = true;
    PresentationPreferences.themePreview.removeListener(_previewChanged);
    unawaited(_reminderSub?.cancel());
    _reminderTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _swipeNudge.isNudging.removeListener(_handleNudgeState);
    _swipeNudge.dispose();
    _nudgeAnimation.dispose();
    _yearMotion.dispose();
    _themeSub?.cancel();
    _lockSub?.cancel();
    _fullCardAd.state.removeListener(_handleFullCardState);
    _fullCardAd.dispose();
    _dayHintTimer?.cancel();
    _reviewTimer?.cancel();
    _highlightTimer?.cancel();
    _retiredPageController?.dispose();
    _retiredPageController = null;
    _pageController.dispose();
    _toasts.dispose();
    super.dispose();
  }

  /// Vite `JournalDayStage.jsx`: ipucu süresini tercihten okur, süre dolana
  /// kadar geri sayım zamanlayıcısı kurar. Rehber yeniden açıldığında süre
  /// sıfırlanmaz (yalnızca ilk kapanış yazar).
  Future<void> _loadDayHint() async {
    if (!mounted) return;
    try {
      final PreferencesStore prefs = context.read<PreferencesStore>();
      final String? raw = await prefs.read(AppConstants.prefDayHintUntil);
      if (!mounted) return;
      final int until = int.tryParse(raw ?? '') ?? 0;
      final int remaining = until - DateTime.now().millisecondsSinceEpoch;
      _dayHintTimer?.cancel();
      // Vite: `hintUntil <= now ? hintUntil : 0` — süresi geçmiş ipucu
      // gösterilmez (`showSwipeHint = hintUntil > expiredUntil`).
      setState(() => _dayHintUntil = remaining > 0 ? until : 0);
      if (remaining > 0) {
        _dayHintTimer = Timer(Duration(milliseconds: remaining), () {
          if (!mounted) return;
          setState(() => _dayHintUntil = 0);
        });
      }
    } catch (_) {
      // Tercih okunamazsa ipucu gösterilmez.
    }
  }

  /// Vite `JournalDayStage.jsx`: yatay kaydırma (`|x| >= 12 && |x| > |y|`)
  /// ipucu kalıcı olarak kapatır.
  void _dismissDayHint() {
    if (!_dayHintVisible) return;
    _dayHintTimer?.cancel();
    setState(() {
      _dayHintDismissedThisOpening = true;
      _dayHintUntil = 0;
    });
  }

  int _indexFor(String dateKey) => DeckPageMath.indexFor(dateKey);

  String _keyForIndex(int index) => DeckPageMath.keyForIndex(index);

  void _onPageChanged(int index) {
    final String key = _keyForIndex(index);
    if (key == _currentPageKey) return;
    _currentPageKey = key;
    MemoriaFeedback.swipe();
    // Gün değişince yarım kalan düzenleme iptal edilir (Vite: kart odağı
    // değişince composer temizlenir).
    if (_editingEntry != null || _pendingImage != null) {
      setState(() {
        _editingEntry = null;
        _pendingImage = null;
        _composerText = null;
      });
    }
    MemoriaFeedback.selection();
    _fullCardAd.refreshDate(key);
    unawaited(_cadence.onDateChanged(key));
    context.read<JournalBloc>().add(JournalDateSelected(key));
  }

  void _syncPage(String key) {
    if (key == _currentPageKey) return;
    final int index = _indexFor(key);
    _currentPageKey = key;
    _fullCardAd.refreshDate(key);
    if (!_pageController.hasClients) return;
    final int current = _pageController.page?.round() ?? index;
    if (current == index) return;
    // Yıl atlamaları yüzlerce günlük mesafedir. Animasyonla ilerlenirse
    // ara sayfalar `onPageChanged` üretir ve her biri yeni gün ziyareti
    // sanılarak reklam kadansını yakar. Uzun sıçramalarda doğrudan hedefe
    // atlanır; kısa gün geçişlerinde animasyon korunur.
    if ((current - index).abs() > 3) {
      _pageController.jumpToPage(index);
      return;
    }
    _pageController.animateToPage(
      index,
      duration: _slideDuration,
      curve: Curves.easeOutCubic,
    );
  }

  void _previewYearDrag(double? dy) {
    if (_yearSettling) return;
    if (dy != null) {
      _yearMotion.value = dy;
    } else if (_yearMotion.value != 0) {
      unawaited(
        _yearMotion.animateTo(
          0,
          duration: motionDuration(context, const Duration(milliseconds: 200)),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  Future<void> _settleYearSwipe(SwipeDirection direction) async {
    if (_navigationBlocked || _yearSettling) {
      _previewYearDrag(null);
      return;
    }
    if (reduceMotion(context)) {
      _yearMotion.value = 0;
      _shiftYear(direction);
      return;
    }

    final String? startingDate = _currentPageKey;
    final double travel =
        MediaQuery.sizeOf(context).height *
        (direction == SwipeDirection.next ? -1 : 1);
    setState(() => _yearSettling = true);
    try {
      await _yearMotion
          .animateTo(
            travel,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeInCubic,
          )
          .orCancel;
      if (!mounted || _navigationBlocked || _currentPageKey != startingDate) {
        return;
      }
      _shiftYear(direction);
      _yearMotion.value = -travel;
      await _yearMotion
          .animateTo(
            0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
          )
          .orCancel;
    } on TickerCanceled {
      // The screen was closed during the transition.
    } finally {
      if (mounted) {
        _yearMotion.value = 0;
        setState(() => _yearSettling = false);
      }
    }
  }

  void _shiftYear(SwipeDirection direction) {
    if (_navigationBlocked) return;
    final JournalBloc bloc = context.read<JournalBloc>();
    final DateTime next = JournalDateUtils.addYears(
      JournalDateUtils.parse(bloc.state.selectedDateKey),
      direction == SwipeDirection.next ? 1 : -1,
    );
    final String key = JournalDateUtils.key(next);
    bloc.add(JournalDateSelected(key));
    _syncPage(key);
    // Vite `onNavigateComplete`: dikey geçiş de tek bir gün ziyaretidir.
    // Ara günler için ayrı cadence olayı üretilmez.
    unawaited(_cadence.onDateChanged(key));
    MemoriaFeedback.yearTravel();
  }

  /// Vite `useCardSwiper.onBeforeNavigate`: tam kart reklamı hazırsa yatay
  /// gezinme PageView'a bırakılmaz; tarih yalnızca kart kapanınca işlenir.
  void _interceptFullCardSwipe({required bool next}) {
    final int index =
        _pageController.page?.round() ??
        _indexFor(_currentPageKey ?? JournalDateUtils.todayKey());
    final String fromKey = _keyForIndex(index);
    final String toKey = _keyForIndex(index + (next ? 1 : -1));
    unawaited(
      _fullCardAd.beforeNavigate(
        axis: 'horizontal',
        direction: next ? 'left' : 'right',
        fromKey: fromKey,
        toKey: toKey,
      ),
    );
  }

  void _onPointerDown(PointerDownEvent event) {
    if (!_navigationBlocked && !_yearSettling) _gestures.down(event);
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_navigationBlocked && !_yearSettling) _gestures.move(event);
  }

  void _onPointerUp(PointerUpEvent event) => _gestures.up(event);

  void _onPointerCancel(PointerCancelEvent event) => _gestures.cancel(event);

  bool _savingEntry = false;
  String? _pendingEntryId;
  Future<bool> _submitText(String text) async {
    if (_savingEntry) return false;
    final String trimmed = text.trim();
    final String? image = _pendingImage;
    if (trimmed.isEmpty && image == null) return false;
    final JournalBloc bloc = context.read<JournalBloc>();
    if (bloc.state.status == JournalStatus.loading ||
        bloc.state.status == JournalStatus.initial) {
      return false;
    }
    final String dateKey = bloc.state.selectedDateKey;
    final JournalEntry? editing = _editingEntry;
    final Completer<bool> completion = Completer<bool>();
    setState(() => _savingEntry = true);
    try {
      if (editing != null) {
        bloc.add(
          JournalEntryUpdated(
            dateKey,
            editing.copyWith(
              text: trimmed,
              image: image,
              clearImage: image == null,
            ),
            completion: completion,
          ),
        );
      } else {
        final DateTime now = DateTime.now();
        final String time =
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
        bloc.add(
          JournalEntrySubmitted(
            dateKey,
            JournalEntry(
              id: _pendingEntryId ??= const Uuid().v4(),
              time: time,
              text: trimmed,
              image: image,
            ),
            completion: completion,
          ),
        );
      }
      final bool saved = await completion.future;
      if (!saved || !mounted) return false;
      setState(() {
        _editingEntry = null;
        _pendingImage = null;
        _pendingEntryId = null;
      });
      MemoriaFeedback.submitted();
      _toasts.show(AppStrings(_language).saved, type: MemoriaToastType.success);
      unawaited(_afterSaved(editing == null));
      return true;
    } finally {
      if (mounted) setState(() => _savingEntry = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Vite `reviewPrompt.js` / `useReviewPrompt.js` — değerlendirme isteği
  // ---------------------------------------------------------------------------

  Future<void> _recordNoteAndMaybeReview({bool allowPrompt = true}) async {
    try {
      final PreferencesStore prefs = context.read<PreferencesStore>();
      final ReviewState state = ReviewState.fromRaw(
        await prefs.read(ReviewPrompt.storageKey),
      );
      if (state.done) return;
      final ReviewState next = state.recordNote();
      await prefs.write(ReviewPrompt.storageKey, next.raw);
      if (allowPrompt && ReviewPrompt.shouldPrompt(next)) _requestReview();
    } catch (_) {
      // Tercih yazılamazsa değerlendirme isteği günlüğü engellemez.
    }
  }

  void _requestReview() {
    final AppStrings strings = AppStrings(_language);
    _reviewTimer?.cancel();
    _reviewTimer = Timer(const Duration(milliseconds: 1200), () async {
      if (!mounted || _reviewBlocked()) return;
      try {
        final ThemeTokens tokens = context.read<ThemeBloc>().state.tokens;
        await showReviewModal(
          context: context,
          tokens: tokens,
          strings: strings,
          prefs: context.read<PreferencesStore>(),
        );
      } catch (_) {
        // Play Store açılamasa bile durum işaretlenir; akış devam eder.
      }
    });
  }

  /// Vite `appInteractionPolicy.isReviewPromptBlocked` + modal/kilit kontrolü.
  bool _reviewBlocked() =>
      InteractionPolicy.reviewBlocked(_interactionSnapshot());

  /// Vite `useJournalEntryActions.startEdit`: composer doldurulur, odaklanır.
  void _onEditEntry(JournalEntry entry) {
    if (_navigationBlocked) return;
    MemoriaFeedback.selection();
    setState(() {
      _editingEntry = entry;
      _composerText = null;
      _pendingImage = entry.image;
      _editToken++;
    });
  }

  /// Vite `onUpdate(id, { color })`: renk güncellenir, hafif dokunsal geri
  /// bildirim verilir (toast yok).
  void _onColorChanged(String dateKey, JournalEntry entry, String? color) {
    if (_savingEntry) return;
    final JournalEntry updated = color == null
        ? entry.copyWith(clearColor: true)
        : entry.copyWith(color: color);
    context.read<JournalBloc>().add(JournalEntryUpdated(dateKey, updated));
    if (_editingEntry?.id == updated.id) {
      setState(() => _editingEntry = updated);
    }
    MemoriaFeedback.light();
  }

  /// Vite `copyToClipboard` + `onCopy(copySuccess)`: panoya kopyala, toast.
  Future<void> _onCopyEntry(JournalEntry entry) async {
    await Clipboard.setData(ClipboardData(text: entry.text));
    if (!mounted) return;
    final AppStrings s = AppStrings(_language);
    _toasts.show(s.copySuccess, type: MemoriaToastType.success);
  }

  /// Vite `deleteEntry`: anında siler, `noteDeleted` + `undo` toast'ı gösterir.
  Future<void> _onDeleteEntry(String dateKey, JournalEntry entry) async {
    if (_savingEntry || _editingEntry?.id == entry.id) return;
    final JournalBloc bloc = context.read<JournalBloc>();
    final Completer<bool> completion = Completer<bool>();
    bloc.add(JournalEntryRemoved(dateKey, entry.id, completion: completion));
    if (!await completion.future || !mounted) return;
    MemoriaFeedback.medium();
    final AppStrings s = AppStrings(_language);
    _toasts.show(
      s.deleted,
      type: MemoriaToastType.neutral,
      duration: const Duration(milliseconds: 6000),
      actionLabel: s.undo,
      onAction: () {
        if (!mounted) return;
        bloc.add(JournalEntryRestored(dateKey, entry));
      },
    );
  }

  void _retryLoad() {
    context.read<JournalBloc>().add(const JournalStarted());
  }

  bool _exportingRecovery = false;
  Future<void> _exportRecovery() async {
    if (_exportingRecovery) return;
    final JournalRepository repository = context.read<JournalRepository>();
    if (repository is! RecoverableJournalRepository) return;
    _exportingRecovery = true;
    final AppStrings strings = AppStrings(_language);
    try {
      final String content = await repository.exportEncryptedRecovery();
      await PlatformBackupFileService().save(
        'memoria_device_recovery_${DateTime.now().millisecondsSinceEpoch}.json',
        content,
      );
    } on Object {
      if (mounted) {
        _toasts.show(strings.loadError, type: MemoriaToastType.error);
      }
    } finally {
      _exportingRecovery = false;
    }
  }

  /// Vite `compressAndResizeImage`: `800×800`, JPEG `0.75` ve data URL.
  Future<void> _recoverLostImage() async {
    if (!MemoriaFeedback.nativeEnabled ||
        _pendingImage != null ||
        _pickingImage) {
      return;
    }
    try {
      final LostDataResponse response = await ImagePicker().retrieveLostData();
      final List<XFile>? files = response.files;
      if (response.isEmpty || files == null || files.isEmpty) return;
      final List<int> bytes = await files.first.readAsBytes();
      if (!mounted || bytes.isEmpty || _pendingImage != null) return;
      setState(
        () => _pendingImage = 'data:image/jpeg;base64,${base64Encode(bytes)}',
      );
    } on Object {
      if (mounted) {
        _toasts.show(
          AppStrings(_language).errorGeneric,
          type: MemoriaToastType.error,
        );
      }
    }
  }

  Future<void> _pickImage() async {
    if (_pickingImage || _savingEntry) return;
    final AppStrings s = AppStrings(_language);
    setState(() => _pickingImage = true);
    try {
      final XFile? picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 75,
      );
      if (picked == null) return;
      final List<int> bytes = await picked.readAsBytes();
      if (bytes.isEmpty) return;
      final String dataUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      if (!mounted) return;
      setState(() => _pendingImage = dataUrl);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(s.errorGeneric)));
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  /// Vite `TimelineModal`: aylık özet gömülü görünüm değil, üst hizalı modal
  /// olarak açılır. Gün seçimi journal bloc'u günceller ve modal kapanır.
  Future<void> _openTimeline(ThemeTokens tokens) async {
    if (_navigationBlocked) return;
    unawaited(_cadence.onInterstitialAction());
    final JournalBloc bloc = context.read<JournalBloc>();
    await showMemoriaDialog<void>(
      context: context,
      tokens: tokens,
      semanticLabel: TimelineStrings(_language).title,
      alignment: Alignment.topCenter,
      builder: (BuildContext dialogContext) => TimelineModal(
        entries: bloc.state.entries,
        tokens: tokens,
        language: _language,
        selectedDateKey: bloc.state.selectedDateKey,
        onDateSelected: (String key) {
          if (!mounted) return;
          context.read<JournalBloc>().add(JournalDateSelected(key));
        },
        onClose: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  void _jumpToToday() {
    if (_navigationBlocked) return;
    MemoriaFeedback.timeWarp();
    final String key = JournalDateUtils.todayKey();
    context.read<JournalBloc>().add(JournalDateSelected(key));
    _syncPage(key);
  }

  /// Vite `Hn` + `Bn`: tüm günleri yükler, son seçilen notu mümkünse
  /// dışlayıp rastgele bir girdi seçer, tarihine atlar ve 7 sn vurgular.
  Future<void> _handleRandomMemory() async {
    if (_savingEntry ||
        _pickingImage ||
        _pendingImage != null ||
        _editingEntry != null) {
      return;
    }
    final AppStrings strings = AppStrings(_language);
    try {
      final Map<String, List<JournalEntry>> allDays = await context
          .read<JournalRepository>()
          .snapshot();
      if (!mounted) return;

      final List<({String dateKey, JournalEntry entry})> all =
          <({String dateKey, JournalEntry entry})>[
            for (final MapEntry<String, List<JournalEntry>> day
                in allDays.entries)
              for (final JournalEntry entry in day.value)
                (dateKey: day.key, entry: entry),
          ];
      if (all.isEmpty) {
        _toasts.show(strings.emptyText, type: MemoriaToastType.info);
        return;
      }

      Iterable<({String dateKey, JournalEntry entry})> candidates = all.where(
        (item) => item.entry.id != _lastRandomEntryId,
      );
      if (candidates.isEmpty) candidates = all;
      final List<({String dateKey, JournalEntry entry})> pool = candidates
          .toList(growable: false);
      final ({String dateKey, JournalEntry entry}) picked =
          pool[math.Random().nextInt(pool.length)];

      _lastRandomEntryId = picked.entry.id;
      final String key = picked.dateKey;
      context.read<JournalBloc>().add(JournalDateSelected(key));
      _syncPage(key);
      _highlightTimer?.cancel();
      setState(() => _highlightedEntryId = picked.entry.id);
      _highlightTimer = Timer(const Duration(seconds: 7), () {
        if (!mounted) return;
        setState(() => _highlightedEntryId = null);
      });
    } catch (_) {
      if (!mounted) return;
      _toasts.show(strings.loadError, type: MemoriaToastType.error);
    }
  }

  String _yearDateLabel(DateTime date) =>
      '${date.day} ${DateLabels.monthName(date.month, _language)}';

  /// Vite `DateGhostIndicators`: ja/zh `年`, ko `년` soneki.
  String get _yearSuffix => switch (_language) {
    'ja' || 'zh' => '年',
    'ko' => '년',
    _ => '',
  };

  Widget _ghostYear({
    required int year,
    required Color color,
    required Color glow,
    required Key key,
    required VoidCallback onTap,
    ValueListenable<double>? revealProgress,
    String? revealDateLabel,
    bool revealPast = false,
    Color? revealColor,
  }) {
    final Widget label = Text(
      '$year$_yearSuffix',
      key: key,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: color,
        fontSize: 22,
        height: 1,
        fontWeight: FontWeight.w600,
        letterSpacing: 1,
        shadows: <Shadow>[Shadow(color: glow, blurRadius: 18)],
      ),
    );
    return SizedBox(
      // Görsel yıl 22px olsa da dokunma hedefi 44dp olmalı (Apple HIG).
      height: MemoriaGeometry.minimumTouchTarget,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: <Widget>[
            label,
            if (revealDateLabel != null && revealProgress != null)
              ValueListenableBuilder<double>(
                valueListenable: revealProgress,
                builder: (BuildContext context, double p, Widget? child) {
                  final double reveal = revealPast
                      ? SwipeNudgeVisual.pastReveal(p)
                      : SwipeNudgeVisual.futureReveal(p);
                  return Positioned(
                    top: 23,
                    child: Opacity(opacity: reveal, child: child),
                  );
                },
                child: Text(
                  revealDateLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: revealColor ?? color,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Yıl önizlemesi sırasında kartlarla birlikte hareket eden, ancak daha
  /// yavaş kayan hayalet yıl katmanı (React `cardStyle` derinlik hissi).
  Widget _yearParallax({required double factor, required Widget child}) {
    return ValueListenableBuilder<double>(
      valueListenable: _yearMotion,
      builder: (BuildContext context, double yearDy, Widget? parallaxChild) {
        return Transform.translate(
          offset: Offset(0, yearDy * factor),
          transformHitTests: false,
          child: parallaxChild,
        );
      },
      child: child,
    );
  }

  /// `PageView` fiziğini bozmadan komşu kartlara derinlik katar: ölçek,
  /// opaklık ve 14px görsel boşluk kaydırma konumuna göre sürekli değişir.
  /// Dikey yıl hareketi burada tüm kartlara uygulanır; eskiden yalnızca odak
  /// kartı taşınıyordu.
  Widget _animatedDeckCard({
    required int index,
    required String dateKey,
    required Widget child,
  }) {
    return KeyedSubtree(
      key: Key('deck_page_$dateKey'),
      child: ListenableBuilder(
        listenable: _pageController,
        builder: (BuildContext context, Widget? _) {
          final double page = _pageController.page ?? index.toDouble();
          return ValueListenableBuilder<double>(
            valueListenable: _yearMotion,
            builder: (BuildContext context, double yearDy, Widget? card) {
              final DeckCardMotion motion = DeckCardMotion.forCard(
                index: index,
                page: page,
                yearDy: yearDy,
              );
              return Transform.translate(
                key: Key('deck_year_motion_$dateKey'),
                offset: Offset(motion.dx, motion.dy),
                transformHitTests: false,
                child: Transform.scale(
                  key: Key('deck_card_scale_$dateKey'),
                  scale: motion.scale,
                  child: Opacity(
                    key: Key('deck_card_opacity_$dateKey'),
                    opacity: motion.opacity,
                    child: card,
                  ),
                ),
              );
            },
            child: child,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
              journal.selectedDateKey,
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
                      const SafeArea(bottom: false, child: SizedBox.shrink()),
                      // Üst Hayalet Yıl (Örn: 2025)
                      _yearParallax(
                        factor: DeckCardMotion.yearGhostParallax,
                        child: _ghostYear(
                          year: prevYear,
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
                      // Orta Alan (Gün Kartları)
                      Expanded(
                        child: Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: _onPointerDown,
                          onPointerMove: _onPointerMove,
                          onPointerUp: _onPointerUp,
                          onPointerCancel: _onPointerCancel,
                          child: NotificationListener<ScrollNotification>(
                            onNotification: (ScrollNotification notification) {
                              if (notification.metrics.axis ==
                                      Axis.horizontal &&
                                  notification.depth == 0) {
                                // Flutter 3.50, dragStartBehavior.down ile
                                // ScrollStartNotification'ı pointer down anında
                                // yayınlıyor. Bu, yatay hareket anlamına gelmez;
                                // yalnızca gerçek dx değişimi yatay jesti keser.
                                if (notification is ScrollUpdateNotification &&
                                    notification.scrollDelta != null &&
                                    notification.scrollDelta! != 0 &&
                                    _gestures.hasHorizontalIntent) {
                                  _gestures.markHorizontalScrollInProgress();
                                }
                                if (notification is ScrollEndNotification &&
                                    _pageController.hasClients &&
                                    !_yearSettling) {
                                  final int? page = _pageController.page
                                      ?.round();
                                  if (page != null) _onPageChanged(page);
                                }
                                return false;
                              }
                              if (notification is ScrollStartNotification ||
                                  notification is ScrollUpdateNotification) {
                                if (notification.metrics.axis ==
                                    Axis.vertical) {
                                  _gestures.markVerticalScrollInProgress(
                                    dy: _gestures.verticalDelta,
                                    extentBefore:
                                        notification.metrics.extentBefore,
                                    extentAfter:
                                        notification.metrics.extentAfter,
                                  );
                                }
                              }
                              return false;
                            },
                            child: LayoutBuilder(
                              builder: (BuildContext context, BoxConstraints constraints) {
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
                                    ValueListenableBuilder<int>(
                                      valueListenable: _fullCardAd.revision,
                                      builder:
                                          (
                                            BuildContext context,
                                            int revision,
                                            Widget? child,
                                          ) => PageView.builder(
                                            physics:
                                                _navigationBlocked ||
                                                    _fullCardAd.gateArmed ||
                                                    _yearSettling
                                                ? const NeverScrollableScrollPhysics()
                                                : DeckPagePhysics(
                                                    () => _indexFor(
                                                      _currentPageKey!,
                                                    ),
                                                  ),
                                            pageSnapping: false,
                                            dragStartBehavior:
                                                DragStartBehavior.down,
                                            scrollBehavior:
                                                ScrollConfiguration.of(
                                                  context,
                                                ).copyWith(
                                                  dragDevices:
                                                      <PointerDeviceKind>{
                                                        ...ScrollConfiguration.of(
                                                          context,
                                                        ).dragDevices,
                                                        PointerDeviceKind.mouse,
                                                      },
                                                ),
                                            controller: _pageController,
                                            itemBuilder:
                                                (
                                                  BuildContext context,
                                                  int index,
                                                ) {
                                                  final String key =
                                                      _keyForIndex(index);
                                                  final bool focused =
                                                      key ==
                                                      journal.selectedDateKey;
                                                  return _animatedDeckCard(
                                                    index: index,
                                                    dateKey: key,
                                                    // viewportFraction zaten
                                                    // min(380, 90vw) uyguluyor; ek
                                                    // padding kartı 8px daraltıyordu.
                                                    child: DayCard(
                                                      dateKey: key,
                                                      entries:
                                                          journal
                                                              .entries[key] ??
                                                          const <
                                                            JournalEntry
                                                          >[],
                                                      tokens: t,
                                                      language: _language,
                                                      isFocused: focused,
                                                      highlightedEntryId:
                                                          _highlightedEntryId,
                                                      isNudging:
                                                          focused &&
                                                          _swipeNudge
                                                              .isNudging
                                                              .value,
                                                      nudgeProgress:
                                                          _swipeNudge.progress,
                                                      onDelete:
                                                          (
                                                            JournalEntry entry,
                                                          ) => _onDeleteEntry(
                                                            key,
                                                            entry,
                                                          ),
                                                      onEditEntry: _onEditEntry,
                                                      onColorChanged:
                                                          (
                                                            JournalEntry entry,
                                                            String? color,
                                                          ) => _onColorChanged(
                                                            key,
                                                            entry,
                                                            color,
                                                          ),
                                                      onCopyEntry: _onCopyEntry,
                                                      onSettings: _openSettings,
                                                      onCalendar: () =>
                                                          _openCalendar(
                                                            t,
                                                            journal
                                                                .selectedDateKey,
                                                          ),
                                                      onSearch: () =>
                                                          _openSearch(
                                                            t,
                                                            journal.entries,
                                                          ),
                                                      onToggleTimeline: () =>
                                                          _openTimeline(t),
                                                    ),
                                                  );
                                                },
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
                                          child: Opacity(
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
                                          child: Opacity(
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
                                        child: MorphFab(
                                          tokens: t,
                                          label: s.todayBtn,
                                          todayWord: s.todayWord,
                                          returnWord: s.returnWord,
                                          dateKey: journal.selectedDateKey,
                                          onTap: _jumpToToday,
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
                      _yearParallax(
                        factor: DeckCardMotion.yearGhostParallax,
                        child: _ghostYear(
                          year: nextYear,
                          color: t.year.future,
                          glow: t.year.futureGlow,
                          key: const Key('deck_next_year'),
                          onTap: () => _shiftYear(SwipeDirection.next),
                          revealProgress: _swipeNudge.progress,
                          revealDateLabel: nextYearDate,
                          revealPast: true,
                          revealColor: t.dateText,
                        ),
                      ),
                      // Composer Bar
                      ComposerBar(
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

  Future<void> _openSearch(ThemeTokens tokens, JournalEntries entries) async {
    if (_navigationBlocked) return;
    final AppStrings s = AppStrings(_language);
    final String? picked = await showMemoriaDialog<String>(
      context: context,
      tokens: tokens,
      semanticLabel: s.searchTitle,
      builder: (BuildContext context) => SearchModal(
        entries: entries,
        tokens: tokens,
        strings: s,
        language: _language,
        onSelectedDate: (String key) {},
      ),
    );
    if (picked != null && mounted) {
      context.read<JournalBloc>().add(JournalDateSelected(picked));
    }
  }

  Future<void> _openCalendar(ThemeTokens tokens, String selectedKey) async {
    if (_navigationBlocked) return;
    final JournalBloc bloc = context.read<JournalBloc>();
    final AppStrings s = AppStrings(_language);
    final String? picked = await showMemoriaDialog<String>(
      context: context,
      tokens: tokens,
      semanticLabel: s.goToDate,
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
          final PdfExportService pdf = context.read<PdfExportService>();
          final JournalRepository repository = context
              .read<JournalRepository>();
          JournalEntries entries = <String, List<JournalEntry>>{
            for (final MapEntry<String, List<JournalEntry>> day
                in bloc.state.entries.entries)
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
          // İptal: modal açık kalır, interstitial fırsatı oluşmaz.
          if (!exported) return;
          if (!mounted || !dialogContext.mounted) return;
          unawaited(_cadence.onInterstitialAction());
          Navigator.of(dialogContext).pop();
        },
        onToday: () =>
            Navigator.of(dialogContext).pop(JournalDateUtils.todayKey()),
      ),
    );
    if (picked != null && mounted) {
      context.read<JournalBloc>().add(JournalDateSelected(picked));
    }
  }

  Future<void> _openSettings() async {
    final ThemeTokens tokens = context.read<ThemeBloc>().state.tokens;
    final AppStrings s = AppStrings(_language);
    final String? language = await showMemoriaDialog<String>(
      context: context,
      tokens: tokens,
      semanticLabel: s.settings,
      maxWidth: 390,
      builder: (BuildContext context) => SettingsScreen(
        currentLanguage: _language,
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
    if (promptText != null) {
      setState(() {
        _composerText = promptText.isEmpty ? null : promptText;
        _editingEntry = null;
        _pendingImage = null;
        _editToken++;
      });
    }
  }
}
