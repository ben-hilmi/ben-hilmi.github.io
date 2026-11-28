import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/design_tokens.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/error/safe_mode.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/i18n/backup_strings.dart';
import '../../core/i18n/lock_strings.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';
import '../../core/utils/presentation_preferences.dart';
import '../../core/i18n/v120_copy.dart';
import '../../domain/repositories/iap_repository.dart';
import '../../data/datasources/preferences.dart';
import '../../domain/repositories/ad_repository.dart';
import '../../domain/repositories/journal_repository.dart';
import '../../domain/repositories/security_repository.dart';
import '../../domain/services/backup_file_service.dart';
import '../../domain/services/journal_reminders.dart';
import '../blocs/lock/lock_bloc.dart';
import '../blocs/lock/lock_event.dart';
import '../blocs/lock/lock_mode.dart';
import '../blocs/lock/lock_state.dart' as lock;
import '../blocs/theme/theme_bloc.dart';
import '../blocs/theme/theme_event.dart';
import '../blocs/theme/theme_state.dart';
import '../modals/app_dialog.dart';
import '../modals/backup_modal.dart';
import 'settings/settings_components.dart';

part 'settings/settings_appearance_view.dart';
part 'settings/settings_security_view.dart';

/// v120 `SettingsModal.jsx` karşılığı.
///
/// Dört ada (island) düzeni:
/// 1. Görünüm & Dil — tema ızgarası, premium temalar, dil seçimi
/// 2. Duyusal Deneyim — titreşim anahtarı
/// 3. Gizlilik & Güvenlik — PIN, arka plan kilidi, reklam gizliliği, Güvenli Mod
/// 4. Yardım & Hakkında — rehber kartı, sürüm ve çevrimdışı depolama bilgisi
///
/// Modal kabuğu `showMemoriaDialog` tarafından sağlanır; bu widget yalnızca
/// panel içeriğini üretir. Dil seçimi `Navigator.pop<String>(code)` ile döner.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.currentLanguage,
    this.onOpenGuide,
    this.onLanguageChanged,
    this.onCadenceAction,
    this.onReminderTimesChanged,
  });

  final String currentLanguage;
  final VoidCallback? onOpenGuide;
  final ValueChanged<String>? onLanguageChanged;

  /// Yedekleme/geri yükleme tamamlandığında ana ekranın reklam kadansını
  /// tetikler. Doğrudan reklam gösterimi yerine bu callback kullanılır.
  final VoidCallback? onCadenceAction;

  /// A6 — hatırlatıcı saatleri değişince ana ekranın native planı yeniden
  /// kurması için bildirim. `JournalReminders` programı burada güncellenir.
  final VoidCallback? onReminderTimesChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late String _language;
  bool _soundEnabled = true;
  bool _moreOptions = false;
  String? _previewId;
  bool _rewardBusy = false;
  bool _hapticsEnabled = true;
  bool _feedbackBusy = false;
  bool _lockBusy = false;
  String _dailyReminderTime = AppConstants.defaultDailyReminderTime;
  String _pastReminderTime = AppConstants.defaultPastReminderTime;
  final ScrollController _scrollController = ScrollController();
  Future<SecuritySummary> _securitySummary = Future<SecuritySummary>.value(
    SecuritySummary.empty,
  );
  String? _message;
  Timer? _messageTimer;

  @override
  void initState() {
    super.initState();
    _language = widget.currentLanguage;
    _securitySummary = _readSecuritySummary();
    unawaited(_loadFeedbackPreferences());
    unawaited(_loadReminderTimes());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _messageTimer?.cancel();
    final ThemeTokens? closingPreview =
        PresentationPreferences.themePreview.value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (identical(
        PresentationPreferences.themePreview.value,
        closingPreview,
      )) {
        PresentationPreferences.themePreview.value = null;
      }
    });
    super.dispose();
  }

  AppStrings get _s => AppStrings(_language);

  BackupStrings get _backup => BackupStrings(_language);

  final BackupFileService _backupFiles = PlatformBackupFileService();

  Future<SecuritySummary> _readSecuritySummary() async {
    final SecurityRepository security = context.read<SecurityRepository>();
    final bool hasPin = await security.hasPin();
    final Duration timeout = await security.lockTimeout();
    return SecuritySummary(hasPin: hasPin, timeout: timeout);
  }

  void _refreshSecuritySummary() {
    setState(() {
      _securitySummary = _readSecuritySummary();
    });
  }

  Future<void> _loadFeedbackPreferences() async {
    final PreferencesStore prefs = context.read<PreferencesStore>();
    final String? sound = await prefs.read(AppConstants.prefSoundEnabled);
    final String? haptics = await prefs.read(AppConstants.prefHapticsEnabled);
    final bool hapticsEnabled = haptics != '0';
    MemoriaFeedback.enabled = hapticsEnabled;
    MemoriaFeedback.soundEnabled = sound != '0';
    if (!mounted) return;
    setState(() {
      _soundEnabled = sound != '0';
      _hapticsEnabled = hapticsEnabled;
    });
  }

  Future<void> _setFeedbackPreference(String key, bool value) async {
    if (_feedbackBusy) return;
    _feedbackBusy = true;
    try {
      await context.read<PreferencesStore>().write(key, value ? '1' : '0');
    } on Object {
      if (mounted) _showMessage(_s.saveError);
      return;
    } finally {
      _feedbackBusy = false;
    }
    if (!mounted) return;
    if (key == AppConstants.prefSoundEnabled) {
      MemoriaFeedback.soundEnabled = value;
    }
    if (key == AppConstants.prefHapticsEnabled) {
      MemoriaFeedback.enabled = value;
    }
    MemoriaFeedback.kind(FeedbackKind.nav);
    setState(() {
      if (key == AppConstants.prefSoundEnabled) {
        _soundEnabled = value;
      } else {
        _hapticsEnabled = value;
      }
    });
  }

  Future<void> _loadReminderTimes() async {
    final PreferencesStore prefs = context.read<PreferencesStore>();
    // Bozuk/eksik kayıtlar ekranda da varsayılan olarak görünür; native plan
    // aynı normalizasyonu kullanır.
    final ReminderSchedule schedule = ReminderSchedule.fromRaw(
      daily: await prefs.read(AppConstants.prefDailyReminderTime),
      past: await prefs.read(AppConstants.prefPastReminderTime),
    );
    if (!mounted) return;
    setState(() {
      _dailyReminderTime = ReminderSchedule.format(
        schedule.dailyHour,
        schedule.dailyMinute,
      );
      _pastReminderTime = ReminderSchedule.format(
        schedule.pastHour,
        schedule.pastMinute,
      );
    });
    JournalReminders.instance.setSchedule(schedule);
  }

  Future<void> _pickReminderTime({required bool daily}) async {
    final String current = daily ? _dailyReminderTime : _pastReminderTime;
    final List<String> parts = current.split(':');
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? (daily ? 18 : 11),
        minute: int.tryParse(parts.last) ?? 0,
      ),
      helpText: _s.reminderTimeDialogTitle,
    );
    if (picked == null || !mounted) return;
    final String value = ReminderSchedule.format(picked.hour, picked.minute);
    try {
      await context.read<PreferencesStore>().write(
        daily
            ? AppConstants.prefDailyReminderTime
            : AppConstants.prefPastReminderTime,
        value,
      );
    } on Object {
      if (mounted) _showMessage(_s.saveError);
      return;
    }
    if (!mounted) return;
    setState(() {
      if (daily) {
        _dailyReminderTime = value;
      } else {
        _pastReminderTime = value;
      }
    });
    JournalReminders.instance.setSchedule(
      ReminderSchedule.fromRaw(
        daily: _dailyReminderTime,
        past: _pastReminderTime,
      ),
    );
    MemoriaFeedback.kind(FeedbackKind.commit);
    widget.onReminderTimesChanged?.call();
  }

  void _showMessage(String message) {
    _messageTimer?.cancel();
    setState(() => _message = message);
    _messageTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() => _message = null);
    });
  }

  void _close() {
    MemoriaFeedback.kind(FeedbackKind.tap);
    Navigator.of(context).pop();
  }

  String _timeoutLabel(Duration timeout) {
    switch (timeout.inMinutes) {
      case 0:
        return _s.immediately;
      case 1:
        return _s.oneMinute;
      case 5:
        return _s.fiveMinutes;
      case 15:
        return _s.fifteenMinutes;
      default:
        return _s.immediately;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ThemeBloc, ThemeState>(
      listener: (BuildContext context, ThemeState state) {
        if (state.message != null) _showMessage(state.message!);
        final String? preview = _previewId;
        if (preview != null && state.isUnlocked(preview)) {
          setState(() => _previewId = null);
          PresentationPreferences.themePreview.value = null;
          context.read<ThemeBloc>().add(ThemeSelected(preview));
        }
      },
      builder: (BuildContext context, ThemeState state) {
        final ThemeTokens t = _previewId == null
            ? state.tokens
            : AppThemes.byId(_previewId!);
        final double available =
            MediaQuery.sizeOf(context).height -
            MediaQuery.paddingOf(context).top -
            76;
        final double height = available.clamp(340.0, 680.0);

        return SizedBox(
          height: height,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SettingsHeader(
                tokens: t,
                title: _s.settings,
                closeLabel: _s.close,
                onClose: _close,
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: AnimatedSwitcher(
                  duration: motionDuration(context, MemoriaGeometry.toastIn),
                  switchInCurve: motionCurve(context, smoothOutCurve),
                  switchOutCurve: motionCurve(context, smoothOutCurve),
                  child: _message == null
                      ? const SizedBox.shrink(
                          key: ValueKey<String>('settings_message_empty'),
                        )
                      : Text(
                          _message!,
                          key: const Key('settings_message'),
                          style: TextStyle(
                            color: t.secondaryText,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView(
                  controller: _scrollController,
                  key: const Key('settings_scroll'),
                  padding: const EdgeInsets.only(bottom: 4),
                  children: <Widget>[
                    _appearanceIsland(t),
                    const SizedBox(height: 12),
                    _sensoryIsland(t),
                    const SizedBox(height: 12),
                    _securityIsland(t),
                    const SizedBox(height: 12),
                    _aboutIsland(t),
                    if (_moreOptions)
                      TextButton.icon(
                        key: const Key('iap_restore'),
                        onPressed: () =>
                            context.read<IapRepository>().restore(),
                        icon: const Icon(Icons.restore),
                        label: Text(_s.restorePurchases),
                      ),
                  ],
                ),
              ),
              Divider(color: t.navBorder),
              Center(
                child: Semantics(
                  expanded: _moreOptions,
                  child: TextButton.icon(
                    key: const Key('settings_more_options'),
                    onPressed: () {
                      setState(() => _moreOptions = !_moreOptions);
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (_scrollController.hasClients) {
                          _scrollController.animateTo(
                            _moreOptions
                                ? _scrollController.position.maxScrollExtent
                                : 0.0,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        }
                      });
                    },
                    style: TextButton.styleFrom(
                      backgroundColor: t.accentSoft,
                      foregroundColor: t.dateText,
                      minimumSize: const Size(
                        0,
                        MemoriaGeometry.minimumTouchTarget,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      shape: const StadiumBorder(),
                      side: BorderSide(color: t.navBorder),
                    ),
                    icon: Icon(
                      _moreOptions ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                    ),
                    label: Text(
                      _s.settingsMoreOptions,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _selectTheme(String id, ThemeState state) {
    MemoriaFeedback.kind(FeedbackKind.nav);
    if (state.isUnlocked(id)) {
      setState(() => _previewId = null);
      PresentationPreferences.themePreview.value = null;
      context.read<ThemeBloc>().add(ThemeSelected(id));
    } else {
      setState(() => _previewId = _previewId == id ? null : id);
      PresentationPreferences.themePreview.value = _previewId == null
          ? null
          : AppThemes.byId(_previewId!);
    }
  }

  Future<void> _watchPreviewReward(ThemeTokens tokens) async {
    if (_rewardBusy) return;
    final String? id = _previewId;
    if (id == null) return;
    _rewardBusy = true;
    bool earned = false;
    try {
      earned = await context.read<AdRepository>().showRewarded();
    } on Object {
      earned = false;
    } finally {
      _rewardBusy = false;
    }
    if (!mounted) return;
    if (!earned) {
      _showMessage(_s.rewardFailed);
      return;
    }
    context.read<ThemeBloc>().add(ThemeRewardGranted(id));
    setState(() => _previewId = null);
    PresentationPreferences.themePreview.value = null;
  }

  void _selectLanguage(String code) => setState(() => _language = code);

  void _restoreFeedbackToggles() => setState(() {
    _soundEnabled = true;
    _hapticsEnabled = true;
  });

  // ---------------------------------------------------------------------------
  // Island 4 — Yardım & Hakkında
  // ---------------------------------------------------------------------------

  Widget _aboutIsland(ThemeTokens t) {
    return SettingsIsland(
      tokens: t,
      icon: Icons.info_outline_rounded,
      label: _s.settingsAbout,
      children: <Widget>[
        Material(
          color: t.accentSoft,
          borderRadius: BorderRadius.circular(MemoriaRadius.chip),
          child: InkWell(
            key: const Key('settings_open_guide'),
            borderRadius: BorderRadius.circular(MemoriaRadius.chip),
            onTap: () {
              MemoriaFeedback.kind(FeedbackKind.commit);
              Navigator.of(context).pop();
              widget.onOpenGuide?.call();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: t.accentStrong.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.explore_outlined,
                      size: 17,
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _s.guideBtn,
                          style: TextStyle(
                            color: t.dateText,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _s.guideSubtitle,
                          style: TextStyle(
                            color: t.secondaryText,
                            fontSize: 11,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: t.secondaryText,
                  ),
                ],
              ),
            ),
          ),
        ),
        Divider(color: t.extras.cardHeaderBorder, height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              '${AppConstants.appName} ${AppConstants.appVersion}',
              style: TextStyle(
                color: t.secondaryText,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Text('•', style: TextStyle(color: t.secondaryText, fontSize: 11)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                _s.offlineStorageNotice,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.secondaryText, fontSize: 11),
              ),
            ),
          ],
        ),
        Divider(color: t.extras.cardHeaderBorder, height: 12),
        Center(
          child: Text(
            '${AppConstants.appName} ${AppConstants.appVersion}',
            style: TextStyle(color: t.secondaryText, fontSize: 11),
          ),
        ),
      ],
    );
  }
}
