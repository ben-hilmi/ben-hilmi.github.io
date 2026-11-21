import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/app_constants.dart';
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
  });

  final String currentLanguage;
  final VoidCallback? onOpenGuide;
  final ValueChanged<String>? onLanguageChanged;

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
  }

  @override
  void dispose() {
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
    MemoriaFeedback.selection();
    setState(() {
      if (key == AppConstants.prefSoundEnabled) {
        _soundEnabled = value;
      } else {
        _hapticsEnabled = value;
      }
    });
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
    MemoriaFeedback.light();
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
              TextButton.icon(
                key: const Key('settings_more_options'),
                onPressed: () => setState(() => _moreOptions = !_moreOptions),
                icon: Icon(
                  _moreOptions ? Icons.expand_less : Icons.expand_more,
                  size: 16,
                ),
                label: Text(_s.settingsMoreOptions),
              ),
            ],
          ),
        );
      },
    );
  }

  static String _flag(String code) =>
      const <String, String>{
        'tr': '🇹🇷',
        'en': '🇬🇧',
        'de': '🇩🇪',
        'pt': '🇵🇹',
        'ja': '🇯🇵',
        'ko': '🇰🇷',
        'zh': '🇨🇳',
      }[code] ??
      '';
  void _selectTheme(String id, ThemeState state) {
    MemoriaFeedback.selection();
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

  Widget _noteAppearance(ThemeTokens t) {
    final V120Copy copy = V120Copy(_language);
    return ValueListenableBuilder<String>(
      valueListenable: PresentationPreferences.noteAppearance,
      builder: (BuildContext context, String mode, Widget? child) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            copy.noteAppearance,
            style: TextStyle(
              color: t.secondaryText,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (final String value in <String>['framed', 'plain'])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Semantics(
                      selected: mode == value,
                      button: true,
                      child: TextButton.icon(
                        key: Key('note_appearance_$value'),
                        style: TextButton.styleFrom(
                          backgroundColor: mode == value
                              ? t.accentSoft
                              : t.entryBg,
                          foregroundColor: mode == value
                              ? t.foreground
                              : t.secondaryText,
                        ),
                        onPressed: () async {
                          try {
                            await PresentationPreferences.setNoteAppearance(
                              context.read<PreferencesStore>(),
                              value,
                            );
                          } on Object {
                            if (mounted) _showMessage(_s.saveError);
                          }
                        },
                        icon: Icon(
                          value == 'plain'
                              ? Icons.format_list_bulleted
                              : Icons.article_outlined,
                          size: 16,
                        ),
                        label: Text(
                          value == 'plain' ? copy.plain : copy.framed,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            copy.appearanceHelp,
            style: TextStyle(
              color: t.secondaryText,
              fontSize: 11.5,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Island 1 — Görünüm & Dil
  // ---------------------------------------------------------------------------

  Widget _appearanceIsland(ThemeTokens t) {
    final ThemeState state = context.watch<ThemeBloc>().state;
    return SettingsIsland(
      tokens: t,
      icon: Icons.palette_outlined,
      label: _s.settingsAppearance,
      children: <Widget>[
        Text(
          _s.theme,
          style: TextStyle(
            color: t.secondaryText,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: t.entryBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.extras.cardHeaderBorder),
          ),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String id in <String>[
                  'light',
                  'dim',
                  'midnight',
                  'glass',
                  'sage',
                  'blossom',
                ])
                  SizedBox(
                    width: (constraints.maxWidth - 8) / 2,
                    height: 56,
                    child: SettingsThemeTile(
                      theme: AppThemes.byId(id),
                      tokens: t,
                      strings: _s,
                      selected: state.tokens.id == id,
                      unlocked: state.isUnlocked(id),
                      previewing: _previewId == id,
                      onTap: () => _selectTheme(id, state),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_previewId != null)
          SettingsPurchaseSection(
            tokens: t,
            strings: _s,
            themeId: _previewId,
            onWatchReward: () => _watchPreviewReward(t),
          ),
        const SizedBox(height: 14),
        _noteAppearance(t),
        Divider(color: t.extras.cardHeaderBorder, height: 20),
        Text(
          _s.languageLabel,
          style: TextStyle(
            color: t.secondaryText,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: PopupMenuButton<String>(
            key: const Key('settings_language_selector'),
            initialValue: _language,
            tooltip: _s.languageLabel,
            color: t.modalBg,
            onSelected: (String code) async {
              try {
                await context.read<PreferencesStore>().write(
                  AppConstants.prefLanguage,
                  code,
                );
              } on Object {
                if (mounted) _showMessage(_s.saveError);
                return;
              }
              if (!mounted) return;
              setState(() => _language = code);
              widget.onLanguageChanged?.call(code);
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              for (final String code in AppConstants.supportedLanguages)
                PopupMenuItem<String>(
                  key: Key('language_$code'),
                  value: code,
                  child: Row(
                    children: <Widget>[
                      Text(_flag(code)),
                      const SizedBox(width: 10),
                      Text(AppStrings.languageName(code)),
                      const Spacer(),
                      if (code == _language)
                        Icon(Icons.check, size: 16, color: t.highlight),
                    ],
                  ),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: t.cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.accentBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(_flag(_language)),
                  const SizedBox(width: 8),
                  Text(AppStrings.languageName(_language)),
                  const SizedBox(width: 8),
                  const Icon(Icons.expand_more, size: 18),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Island 2 — Duyusal Deneyim
  // ---------------------------------------------------------------------------

  Widget _sensoryIsland(ThemeTokens t) {
    return SettingsIsland(
      tokens: t,
      icon: Icons.graphic_eq_rounded,
      label: _s.settingsSensory,
      children: <Widget>[
        SettingsToggleRow(
          key: const Key('settings_sound'),
          tokens: t,
          icon: Icons.volume_up_outlined,
          label: _s.soundLabel,
          value: _soundEnabled,
          onChanged: (bool value) =>
              _setFeedbackPreference(AppConstants.prefSoundEnabled, value),
        ),
        Divider(color: t.extras.cardHeaderBorder, height: 12),
        SettingsToggleRow(
          key: const Key('settings_haptics'),
          tokens: t,
          icon: Icons.vibration_rounded,
          label: _s.hapticsLabel,
          value: _hapticsEnabled,
          onChanged: (bool value) =>
              _setFeedbackPreference(AppConstants.prefHapticsEnabled, value),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Island 3 — Gizlilik & Güvenlik
  // ---------------------------------------------------------------------------

  Widget _securityIsland(ThemeTokens t) {
    final SecurityRepository security = context.read<SecurityRepository>();
    final lock.LockState lockState = context.watch<LockBloc>().state;
    final LockStrings lockStrings = LockStrings(_language);
    return SettingsIsland(
      tokens: t,
      icon: Icons.shield_outlined,
      label: _s.settingsSecurity,
      children: <Widget>[
        SettingsLockModeSelector(
          tokens: t,
          strings: lockStrings,
          mode: lockState.mode,
          deviceAvailable: lockState.biometricsAvailable,
          onSelect: (LockMode mode) => _selectLockMode(t, mode),
        ),
        Divider(color: t.extras.cardHeaderBorder, height: 12),
        if (_moreOptions)
          FutureBuilder<SecuritySummary>(
            future: _securitySummary,
            builder:
                (
                  BuildContext context,
                  AsyncSnapshot<SecuritySummary> snapshot,
                ) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: t.highlight,
                          ),
                        ),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        _s.errorGeneric,
                        style: TextStyle(color: t.danger, fontSize: 12),
                      ),
                    );
                  }
                  final SecuritySummary summary =
                      snapshot.data ?? SecuritySummary.empty;
                  return Column(
                    children: <Widget>[
                      if (summary.hasPin)
                        SettingsActionRow(
                          key: const Key('security_pin_toggle'),
                          tokens: t,
                          icon: Icons.lock_outline,
                          title: _s.pinOn,
                          trailing: _s.pinActiveStatus,
                          onTap: () => _confirmRemovePin(t),
                        ),
                      SettingsActionRow(
                        key: const Key('security_timeout'),
                        tokens: t,
                        icon: Icons.timer_outlined,
                        title: _s.backgroundLock,
                        trailing: _timeoutLabel(summary.timeout),
                        onTap: () =>
                            _showTimeoutDialog(t, security, summary.timeout),
                      ),
                    ],
                  );
                },
          ),
        Divider(color: t.extras.cardHeaderBorder, height: 12),
        BackupActionsSection(
          tokens: t,
          strings: _s,
          backup: _backup,
          language: _language,
          repository: context.read<JournalRepository>(),
          prefs: context.read<PreferencesStore>(),
          files: _backupFiles,
          onMessage: _showMessage,
        ),
        Divider(color: t.extras.cardHeaderBorder, height: 12),
        if (_moreOptions)
          SettingsActionRow(
            key: const Key('settings_privacy_options'),
            tokens: t,
            icon: Icons.privacy_tip_outlined,
            title: _s.privacyOptions,
            onTap: () async {
              await context.read<AdRepository>().showPrivacyOptionsForm();
              if (mounted) _showMessage(_s.privacyOptions);
            },
          ),
        Divider(color: t.extras.cardHeaderBorder, height: 12),
        if (_moreOptions)
          SettingsActionRow(
            key: const Key('safe_mode'),
            tokens: t,
            icon: Icons.healing_outlined,
            title: _s.safeModeTitle,
            subtitle: _s.safeModeBody,
            onTap: () => _startSafeMode(t),
          ),
      ],
    );
  }

  Future<void> _selectLockMode(ThemeTokens t, LockMode mode) async {
    if (_lockBusy) return;
    _lockBusy = true;
    try {
      final LockStrings ls = LockStrings(_language);
      final SecurityRepository security = context.read<SecurityRepository>();
      final bool hasPin = await security.hasPin();
      if (!mounted) return;

      if (mode == LockMode.device &&
          !context.read<LockBloc>().state.biometricsAvailable) {
        _showMessage(ls.lockNotSet);
        return;
      }
      if (mode == LockMode.device) {
        final bool ok = await security.authenticateBiometric();
        if (!mounted) return;
        if (!ok) {
          _showMessage(ls.lockCancelled);
          return;
        }
      }
      if (mode == LockMode.pin && !hasPin) {
        final String? pin = await _showPinDialog(t);
        if (pin == null || !mounted) return;
        final Completer<bool> created = Completer<bool>();
        context.read<LockBloc>().add(LockPinCreated(pin, completion: created));
        if (!await created.future || !mounted) return;
        _refreshSecuritySummary();
      }
      final Completer<bool> changed = Completer<bool>();
      context.read<LockBloc>().add(LockModeSelected(mode, completion: changed));
      final bool ok = await changed.future;
      if (ok && mounted) _showMessage(ls.lockChanged);
    } finally {
      _lockBusy = false;
    }
  }

  Future<void> _startSafeMode(ThemeTokens t) async {
    final bool? ok = await showMemoriaDialog<bool>(
      context: context,
      tokens: t,
      semanticLabel: _s.safeModeTitle,
      builder: (BuildContext context) => SettingsConfirmDialog(
        tokens: t,
        title: _s.safeModeTitle,
        body: _s.safeModeBody,
        confirmLabel: _s.startSafeMode,
        cancelLabel: _s.cancel,
      ),
    );
    if (ok != true || !mounted) return;
    await SafeModeService(context.read<PreferencesStore>()).reset(
      afterReset: () async {
        context.read<ThemeBloc>().add(
          const ThemeSelected(AppConstants.defaultThemeId),
        );
      },
    );
    if (!mounted) return;
    setState(() {
      _soundEnabled = true;
      _hapticsEnabled = true;
    });
    _showMessage(_s.safeModeBody);
  }

  Future<String?> _showPinDialog(ThemeTokens t) => showMemoriaDialog<String>(
    context: context,
    tokens: t,
    semanticLabel: _s.createPin,
    builder: (BuildContext context) => SettingsPinPromptDialog(
      tokens: t,
      title: _s.createPin,
      hint: _s.digitsHint,
      cancelLabel: _s.cancel,
      saveLabel: _s.save,
    ),
  );

  Future<void> _confirmRemovePin(ThemeTokens t) async {
    final bool? ok = await showMemoriaDialog<bool>(
      context: context,
      tokens: t,
      semanticLabel: _s.removePinQuestion,
      builder: (BuildContext context) => SettingsConfirmDialog(
        tokens: t,
        title: _s.removePinQuestion,
        confirmLabel: _s.remove,
        cancelLabel: _s.cancel,
      ),
    );
    if (ok == true && mounted) {
      if (_lockBusy) return;
      _lockBusy = true;
      final Completer<bool> cleared = Completer<bool>();
      context.read<LockBloc>().add(LockPinCleared(completion: cleared));
      final bool success = await cleared.future;
      _lockBusy = false;
      if (!success || !mounted) return;
      _refreshSecuritySummary();
      _showMessage(_s.pinOff);
    }
  }

  Future<void> _showTimeoutDialog(
    ThemeTokens t,
    SecurityRepository security,
    Duration current,
  ) async {
    final int currentMinutes = current.inMinutes;
    final int? choice = await showMemoriaDialog<int>(
      context: context,
      tokens: t,
      semanticLabel: _s.lockTimeout,
      builder: (BuildContext context) => SettingsOptionsDialog(
        tokens: t,
        title: _s.lockTimeout,
        current: currentMinutes,
        options: <int, String>{
          0: _s.immediately,
          1: _s.oneMinute,
          5: _s.fiveMinutes,
        },
      ),
    );
    if (choice == null || !mounted) return;
    await security.setLockTimeout(Duration(minutes: choice));
    if (!mounted) return;
    _refreshSecuritySummary();
  }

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
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: const Key('settings_open_guide'),
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              MemoriaFeedback.medium();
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
                            fontSize: 11.5,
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
              '${AppConstants.appName} 12.1.0',
              style: TextStyle(
                color: t.secondaryText,
                fontSize: 11.5,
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
                style: TextStyle(color: t.secondaryText, fontSize: 11.5),
              ),
            ),
          ],
        ),
        Divider(color: t.extras.cardHeaderBorder, height: 12),
        Column(
          children: <Widget>[
            Text(
              'POWERED by HİLMİ',
              style: TextStyle(
                color: t.foreground,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '2026',
              style: TextStyle(
                color: t.secondaryText,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
