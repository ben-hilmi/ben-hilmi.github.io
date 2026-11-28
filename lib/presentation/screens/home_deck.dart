import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/physics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/design_tokens.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/i18n/backup_strings.dart';
import '../../core/i18n/timeline_strings.dart';
import '../../core/i18n/v120_copy.dart';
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
import '../../domain/services/ad_timing.dart';
import '../../domain/services/backup_file_service.dart';
import '../../domain/services/full_card_ad_diagnostics.dart';
import '../../domain/services/full_card_ad_flow.dart';
import '../../domain/services/interaction_policy.dart';
import '../../domain/services/pdf_export_service.dart';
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
import '../widgets/animated_deck_card.dart';
import '../widgets/composer_bar.dart';
import '../widgets/day_card.dart';
import '../widgets/day_swipe_hint.dart';
import '../widgets/full_card_native_ad.dart';
import '../widgets/ghost_year.dart';
import '../widgets/memoria_blobs.dart';
import '../widgets/memoria_toast.dart';
import '../controllers/home/home_deck_ad_invalidator.dart';
import '../controllers/home/home_deck_draft_controller.dart';
import '../controllers/home/home_deck_reminders_controller.dart';
import '../controllers/home/home_deck_review_controller.dart';
import '../utils/deck_card_motion.dart';
import '../utils/deck_gesture_tracker.dart';
import '../utils/home_ad_style.dart';
import '../utils/home_deck_layout.dart';
import '../widgets/deck_widgets.dart';
import '../widgets/storage_error_notice.dart';
import 'settings/settings_page.dart';

part 'home/home_deck_view.dart';
part 'home/home_deck_motion.dart';
part 'home/home_deck_dialogs.dart';
part 'home/home_deck_drafts.dart';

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
  static const SpringDescription _deckSpring = SpringDescription(
    mass: 1,
    stiffness: 300,
    damping: 34,
  );

  /// Her `setState` sonrası post-frame kuyruğuna yeni callback eklenmesin;
  /// kare başına en fazla bir güncelleme planlanır.
  late final AdBlockedInvalidator _adInvalidator;

  late final AdCadenceEngine _cadence;
  late final FullCardAdFlow _fullCardAd;
  AdNativeStyle? _currentAdStyle;
  StreamSubscription<ThemeState>? _themeSub;
  AdNativeView? _activeAdView;
  String? _activeAdSlot;
  bool _adDisposed = false;

  /// Ham pointer durum makinesi: ipucu kapatma, tam kart engelleme ve yıl kaydırma.
  late final DeckGestureTracker _gestures;
  late final AnimationController _deckAnimation;
  final ValueNotifier<Offset> _deckDrag = ValueNotifier<Offset>(Offset.zero);
  final ValueNotifier<SwipeAxis?> _deckSwipeAxis = ValueNotifier<SwipeAxis?>(
    null,
  );
  final ValueNotifier<bool> _deckControlsVisible = ValueNotifier<bool>(true);
  Timer? _deckControlsTimer;
  final ScrollController _entriesController = ScrollController(
    keepScrollOffset: false,
  );
  Tween<Offset>? _dragTween;
  bool _deckSettling = false;
  MemoriaToastController get _toasts => MemoriaToastScope.of(context);
  late String _language;
  late String _currentPageKey;

  /// İlk yatay kaydırma her zaman tarih değiştirir; reklam bu jesti alamaz.
  bool _firstHorizontalSwipeDone = false;

  /// Vite `InputBar` akışı: seçilen fotoğraf gönderilene kadar composer'da
  /// bekletilir ve not ile birlikte tek girdi olarak kaydedilir.
  String? _pendingImage;
  bool _pickingImage = false;
  late final HomeDeckRemindersController _reminders;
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

  void _refreshReminders() => _reminders.refresh();

  void _consumeReminder() => _reminders.consume();

  /// Hatırlatıcıdan gelen navigasyonu widget katmanında uygular: mevcut
  /// rota yığını temizlenir, tarih seçilir ve varsa not 7 sn vurgulanır.
  void _handleReminderNavigation(ReminderNavigation event) {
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
    final bool prompted = await _reminders.requestPermissionAfterSave();
    if (!mounted) return;
    _refreshReminders();
    _showReminderPermissionConnector();
    if (isNew) await _recordNoteAndMaybeReview(allowPrompt: !prompted);
  }

  /// A5: izin gerekçesi veya kalıcı ret durumunda tek toast kanalı üzerinden
  /// açıklama ve "Ayarlarda aç" bağlantısı gösterilir.
  void _showReminderPermissionConnector() {
    final ReminderPermissionOutcome outcome =
        JournalReminders.instance.lastPermissionOutcome;
    if (outcome != ReminderPermissionOutcome.rationale &&
        outcome != ReminderPermissionOutcome.permanentlyDenied) {
      return;
    }
    final bool permanent =
        outcome == ReminderPermissionOutcome.permanentlyDenied;
    final V120Copy copy = V120Copy(_language);
    _toasts.show(
      copy.notificationRationale,
      type: permanent ? MemoriaToastType.warning : MemoriaToastType.info,
      actionLabel: permanent
          ? copy.openNotificationSettings
          : copy.notificationAllow,
      onAction: () {
        if (permanent) {
          unawaited(JournalReminders.instance.openNotificationSettings());
        } else {
          unawaited(JournalReminders.instance.requestPermissionAgain());
        }
      },
    );
  }

  /// Vite `startEdit`: düzenlenen not ve composer'ı doldurma jetonu.
  JournalEntry? _editingEntry;
  int _editToken = 0;

  /// Vite `useOnboardingFlow`: rehberden gelen ilham metniyle composer'ı
  /// programatik olarak doldurur (`editToken` ile birlikte kullanılır).
  String? _composerText;
  late final HomeDeckDraftController _draft;
  bool _restoredComposer = false;

  /// Vite `useRandomMemory`: son seçilen id bir sonraki seçimde dışlanır.
  /// `highlightedEntryId` 7 sn sonra otomatik temizlenir.
  String? _lastRandomEntryId;
  String? _highlightedEntryId;
  String? _revealAnchorId;
  String? _revealAnchorDate;
  SearchViewState? _searchViewState;
  Timer? _highlightTimer;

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
  late final HomeDeckReviewController _review;
  final FocusNode _composerFocus = FocusNode();
  final GlobalKey _calendarPaneKey = GlobalKey();
  bool _composerFocused = false;

  /// Masaüstü odak modu: yan paneller kapanır, yalnızca gün kartı kalır.
  /// Tercih SharedPreferences'da saklanır; Safe Mode ile sıfırlanır.
  bool _focusMode = false;

  Future<void> _loadFocusMode(PreferencesStore prefs) async {
    final String? raw = await prefs.read(AppConstants.prefFocusMode);
    if (!mounted) return;
    setState(() => _focusMode = raw == '1');
  }

  Future<void> _setFocusMode(bool enabled) async {
    if (_focusMode == enabled) return;
    final PreferencesStore prefs = context.read<PreferencesStore>();
    setState(() => _focusMode = enabled);
    try {
      await prefs.write(AppConstants.prefFocusMode, enabled ? '1' : '0');
    } on Object {
      if (!mounted) return;
      setState(() => _focusMode = !enabled);
      _toasts.show(
        AppStrings(_language).saveError,
        type: MemoriaToastType.error,
      );
    }
  }

  /// `LockGate` açılış doğrulaması sırasında `ExcludeFocus` uyguladığı için
  /// TextField'ın `autofocus` isteği kaybolabilir. Kilit açılınca odağı bir
  /// kez geri kurmak için kullanılır.
  bool _composerFocusPending = true;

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
    _adInvalidator.markDirty();
  }

  @override
  void initState() {
    super.initState();
    _adInvalidator = AdBlockedInvalidator(
      addPostFrameCallback: (VoidCallback callback) =>
          WidgetsBinding.instance.addPostFrameCallback((_) {
            callback();
          }),
      isActive: () => !_adDisposed && mounted,
      flush: _updateAdBlocked,
    );
    WidgetsBinding.instance.addObserver(this);
    _deckAnimation = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        final Tween<Offset>? tween = _dragTween;
        if (tween != null) {
          _deckDrag.value = tween.transform(_deckAnimation.value);
        }
      });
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
    _reminders = HomeDeckRemindersController(
      opened: JournalReminders.instance.opened,
      configure: JournalReminders.instance.configure,
      takePending: JournalReminders.instance.takePending,
      requestPermissionAfterSave:
          JournalReminders.instance.requestPermissionAfterSave,
      setPrivacy: JournalReminders.instance.setPrivacy,
      entries: () => context.read<JournalBloc>().state.entries,
      language: () => _language,
      isRedacted: () => context.read<LockBloc>().state.mode.value != 'off',
      isActive: () => mounted && !_adDisposed,
      isJournalReady: () =>
          context.read<JournalBloc>().state.status == JournalStatus.ready,
      canConsume: () =>
          mounted &&
          !_navigationBlocked &&
          context.read<LockBloc>().state.status == lock.LockStatus.unlocked,
      onNavigate: _handleReminderNavigation,
    );
    _review = HomeDeckReviewController(
      prefs: context.read<PreferencesStore>(),
      isActive: () => mounted && !_adDisposed,
      isBlocked: _reviewBlocked,
      language: () => _language,
      tokens: () => context.read<ThemeBloc>().state.tokens,
      showModal:
          (AppStrings strings, ThemeTokens tokens, PreferencesStore prefs) =>
              showReviewModal(
                context: context,
                tokens: tokens,
                strings: strings,
                prefs: prefs,
              ),
    );
    _reminders.attach();
    final PreferencesStore prefs = context.read<PreferencesStore>();
    unawaited(_loadFocusMode(prefs));
    final AdRepository ads = context.read<AdRepository>();
    final AdTiming timings = AdTiming(prefs);
    _cadence = AdCadenceEngine(
      ads: ads,
      readShownCount: timings.readShownCount,
      writeShownCount: timings.writeShownCount,
    );
    _fullCardAd = FullCardAdFlow(
      preferences: prefs,
      ads: ads,
      diagnostics: FullCardAdDiagnostics(prefs),
      onCommit: _onFullCardCommit,
    );
    _fullCardAd.state.addListener(_handleFullCardState);
    _gestures = DeckGestureTracker(
      canScrollEntries: _canScrollEntries,
      onUserInteraction: () => _swipeNudge.onUserInteraction(),
      onDrag: _onDeckDrag,
      onSwipe: (axis, direction, velocity) =>
          unawaited(_settleDeckSwipe(axis, direction, velocity)),
      onHorizontalDrag: _dismissDayHint,
    );
    _themeSub = context.read<ThemeBloc>().stream.listen((ThemeState state) {
      if (!_adDisposed) {
        unawaited(_fullCardAd.setStyle(_adStyle(state.tokens)));
      }
    });
    _lockSub = context.read<LockBloc>().stream.listen((lock.LockState state) {
      if (mounted && !_adDisposed) {
        _updateAdBlocked();
        _reminders.handlePrivacyChange(state.mode.value != 'off');
        if (state.status == lock.LockStatus.unlocked) {
          _restoreInitialComposerFocus();
        }
      }
    });
    if (context.read<LockBloc>().state.status == lock.LockStatus.unlocked) {
      _restoreInitialComposerFocus();
    }
    _currentPageKey = context.read<JournalBloc>().state.selectedDateKey;
    final JournalRepository journal = context.read<JournalRepository>();
    _draft = HomeDeckDraftController(
      repository: journal is DraftJournalRepository ? journal : null,
      snapshot: () => HomeDeckDraftSnapshot(
        text: _composerText,
        image: _pendingImage,
        editingEntry: _editingEntry,
      ),
      currentDateKey: () => _currentPageKey,
      isActive: () => mounted && !_adDisposed,
      onStorageError: () {
        _toasts.show(
          AppStrings(_language).draftSaveError,
          type: MemoriaToastType.error,
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _refreshReminders();
      _consumeReminder();
      unawaited(
        _restoreDraft().then<void>((_) async {
          if (mounted) await _recoverLostImage();
        }),
      );
      unawaited(_loadDayHint());
      unawaited(_maybeShowOnboarding());
      unawaited(_initializeFullCardAd());
    });
  }

  AdNativeStyle _adStyle(ThemeTokens tokens) {
    final AdNativeStyle style = HomeDeckAdStyle.fromTokens(
      tokens,
      AppStrings(_language),
    );
    _currentAdStyle = style;
    return style;
  }

  Future<void> _initializeFullCardAd() async {
    if (!mounted) return;
    final ThemeTokens tokens = context.read<ThemeBloc>().state.tokens;
    await _fullCardAd.initialize(
      currentDateKey: _currentPageKey,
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
    if (state != AppLifecycleState.resumed) {
      unawaited(_draft.flushAndWait());
    }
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

  /// Açılışta kilit doğrulaması bitene kadar besteci odağı alınamaz; kilit
  /// açıldığında tek seferlik olarak yeniden istenir. Rehber oynayacaksa veya
  /// taslak geri yüklenecekse odak bilinçli olarak verilmez.
  void _restoreInitialComposerFocus() {
    if (!_composerFocusPending) return;
    _composerFocusPending = false;
    if (_guideWillPlay || _restoredComposer) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _composerFocus.hasFocus || _navigationBlocked) return;
      _composerFocus.requestFocus();
    });
  }

  void _updateAdBlocked() {
    if (_adDisposed) return;
    _fullCardAd.setBlocked(InteractionPolicy.adBlocked(_interactionSnapshot()));
  }

  void _onFullCardCommit(String nextKey, String axis) {
    if (!mounted) return;
    _syncPage(nextKey);
    context.read<JournalBloc>().add(JournalDateSelected(nextKey));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _swipeNudge.setReducedMotion(MediaQuery.disableAnimationsOf(context));
  }

  @override
  void didUpdateWidget(covariant HomeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.language != oldWidget.language) _language = widget.language;
  }

  @override
  void dispose() {
    _draft.dispose();
    // State.dispose senkron olduğu için await edilemez; flushAndWait bekleyen
    // debounce'u iptal edip yazıyı repository'nin seri kuyruğuna alır.
    // Gerçek kapanma sınırı MemoriaApp.dispose içindeki journal.close()'dur.
    unawaited(_draft.flushAndWait());
    _adDisposed = true;
    PresentationPreferences.themePreview.removeListener(_previewChanged);
    _reminders.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _swipeNudge.isNudging.removeListener(_handleNudgeState);
    _swipeNudge.dispose();
    _nudgeAnimation.dispose();
    _deckAnimation.dispose();
    _deckDrag.dispose();
    _deckControlsTimer?.cancel();
    _deckControlsVisible.dispose();
    _deckSwipeAxis.dispose();
    _entriesController.dispose();
    _composerFocus.dispose();
    _themeSub?.cancel();
    _lockSub?.cancel();
    _adInvalidator.dispose();
    _fullCardAd.state.removeListener(_handleFullCardState);
    _fullCardAd.dispose();
    _dayHintTimer?.cancel();
    _review.dispose();
    _highlightTimer?.cancel();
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

  bool _savingEntry = false;
  String? get _pendingEntryId => _draft.pendingEntryId;
  set _pendingEntryId(String? value) => _draft.pendingEntryId = value;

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
    _draft.prepareForSubmit();
    _draft.flush();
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
      if (!saved) return false;
      _clearComposerDraft();
      if (!mounted) return false;
      setState(() {
        _composerText = null;
        _editingEntry = null;
        _pendingImage = null;
        _pendingEntryId = null;
        _restoredComposer = false;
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

  Future<void> _recordNoteAndMaybeReview({bool allowPrompt = true}) =>
      _review.recordNoteAndMaybeReview(allowPrompt: allowPrompt);

  /// Vite `appInteractionPolicy.isReviewPromptBlocked` + modal/kilit kontrolü.
  bool _reviewBlocked() =>
      InteractionPolicy.reviewBlocked(_interactionSnapshot());

  /// Vite `useJournalEntryActions.startEdit`: composer doldurulur, odaklanır.
  void _onEditEntry(JournalEntry entry) {
    if (_navigationBlocked) return;
    MemoriaFeedback.kind(FeedbackKind.nav);
    setState(() {
      _editingEntry = entry;
      _restoredComposer = false;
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
    MemoriaFeedback.kind(FeedbackKind.tap);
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
    MemoriaFeedback.kind(FeedbackKind.commit);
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
      _queueDraft();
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
      _queueDraft();
    } catch (_) {
      if (!mounted) return;
      _toasts.show(s.errorGeneric, type: MemoriaToastType.error);
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  /// Vite `TimelineModal`: aylık özet gömülü görünüm değil, üst hizalı modal
  /// olarak açılır. Gün seçimi journal bloc'u günceller ve modal kapanır.
  /// Geçiş reklamı ve gün grupları arasındaki banner'lar gösterilmez.
  Future<void> _openTimeline(ThemeTokens tokens) async {
    if (_navigationBlocked) return;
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

      if (_savingEntry ||
          _pickingImage ||
          _pendingImage != null ||
          _editingEntry != null) {
        return;
      }
      _lastRandomEntryId = picked.entry.id;
      _revealEntry(picked.dateKey, picked.entry.id);
    } catch (_) {
      if (!mounted) return;
      _toasts.show(strings.loadError, type: MemoriaToastType.error);
    }
  }

  void _revealEntry(String dateKey, String entryId) {
    context.read<JournalBloc>().add(JournalDateSelected(dateKey));
    _syncPage(dateKey);
    _highlightTimer?.cancel();
    setState(() {
      _revealAnchorDate = dateKey;
      _revealAnchorId = entryId;
      _highlightedEntryId = entryId;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _currentPageKey != dateKey ||
          _revealAnchorId != entryId ||
          _entriesController.positions.length != 1) {
        return;
      }
      _entriesController.jumpTo(0);
    });
    _highlightTimer = Timer(const Duration(seconds: 7), () {
      if (mounted) setState(() => _highlightedEntryId = null);
    });
  }

  @override
  Widget build(BuildContext context) => _buildDeck(context);
}
