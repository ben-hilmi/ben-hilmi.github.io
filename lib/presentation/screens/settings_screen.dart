import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/ad_constants.dart';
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
import '../../data/datasources/preferences.dart';
import '../../domain/repositories/ad_repository.dart';
import '../../domain/repositories/iap_repository.dart';
import '../../domain/repositories/journal_repository.dart';
import '../../domain/repositories/security_repository.dart';
import '../../domain/services/backup_file_service.dart';
import '../modals/backup_modal.dart';
import '../blocs/lock/lock_bloc.dart';
import '../blocs/lock/lock_event.dart';
import '../blocs/lock/lock_mode.dart';
import '../blocs/lock/lock_state.dart' as lock;
import '../blocs/theme/theme_bloc.dart';
import '../blocs/theme/theme_event.dart';
import '../blocs/theme/theme_state.dart';
import '../modals/app_dialog.dart';

/// v120 `SettingsModal.jsx` karşılığı.
///
/// Dört ada (island) düzeni:
/// 1. Görünüm & Dil — tema ızgarası, premium temalar, dil seçimi
/// 2. Duyusal Deneyim — kart sesi ve titreşim anahtarları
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
  });

  final String currentLanguage;
  final VoidCallback? onOpenGuide;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late String _language;
  bool _soundEnabled = true;
  bool _hapticsEnabled = true;
  Future<_SecuritySummary> _securitySummary =
      Future<_SecuritySummary>.value(_SecuritySummary.empty);
  String? _message;
  Timer? _messageTimer;

  @override
  void initState() {
    super.initState();
    _language = widget.currentLanguage;
    // Rebuild'lerde yeni future üretilmesin; PIN/kilit satırları titremesin.
    _securitySummary = _readSecuritySummary();
    unawaited(_loadFeedbackPreferences());
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    super.dispose();
  }

  AppStrings get _s => AppStrings(_language);

  BackupStrings get _backup => BackupStrings(_language);

  final BackupFileService _backupFiles = PlatformBackupFileService();

  Future<_SecuritySummary> _readSecuritySummary() async {
    final SecurityRepository security = context.read<SecurityRepository>();
    final bool hasPin = await security.hasPin();
    final Duration timeout = await security.lockTimeout();
    return _SecuritySummary(hasPin: hasPin, timeout: timeout);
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
    if (!mounted) return;
    setState(() {
      _soundEnabled = sound != '0';
      _hapticsEnabled = hapticsEnabled;
    });
  }

  Future<void> _setFeedbackPreference(String key, bool value) async {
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
    await context.read<PreferencesStore>().write(key, value ? '1' : '0');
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
    return BlocBuilder<ThemeBloc, ThemeState>(
      builder: (BuildContext context, ThemeState state) {
        final ThemeTokens t = state.tokens;
        final double available = MediaQuery.sizeOf(context).height -
            MediaQuery.paddingOf(context).top -
            76;
        final double height = available.clamp(340.0, 680.0);

        return SizedBox(
          height: height,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _Header(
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
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Island 1 — Görünüm & Dil
  // ---------------------------------------------------------------------------

  Widget _appearanceIsland(ThemeTokens t) {
    final ThemeState state = context.watch<ThemeBloc>().state;
    return _Island(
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
          child: GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.7,
            children: <Widget>[
              for (final ThemeTokens theme in AppThemes.all)
                _ThemeTile(
                  theme: theme,
                  tokens: t,
                  strings: _s,
                  selected: theme.id == state.tokens.id,
                  unlocked: state.isUnlocked(theme.id),
                ),
            ],
          ),
        ),
        _PurchaseSection(tokens: t, strings: _s),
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
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final String code in AppConstants.supportedLanguages)
              _LanguageChip(
                code: code,
                label: AppStrings.languageName(code),
                tokens: t,
                selected: code == _language,
                onTap: () {
                  MemoriaFeedback.selection();
                  Navigator.of(context).pop<String>(code);
                },
              ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Island 2 — Duyusal Deneyim
  // ---------------------------------------------------------------------------

  Widget _sensoryIsland(ThemeTokens t) {
    return _Island(
      tokens: t,
      icon: Icons.graphic_eq_rounded,
      label: _s.settingsSensory,
      children: <Widget>[
        _ToggleRow(
          key: const Key('settings_sound'),
          tokens: t,
          icon: Icons.volume_up_outlined,
          label: _s.soundLabel,
          value: _soundEnabled,
          onChanged: (bool value) =>
              _setFeedbackPreference(AppConstants.prefSoundEnabled, value),
        ),
        Divider(color: t.extras.cardHeaderBorder, height: 12),
        _ToggleRow(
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
    return _Island(
      tokens: t,
      icon: Icons.shield_outlined,
      label: _s.settingsSecurity,
      children: <Widget>[
        _LockModeSelector(
          tokens: t,
          strings: lockStrings,
          mode: lockState.mode,
          deviceAvailable: lockState.biometricsAvailable,
          onSelect: (LockMode mode) => _selectLockMode(t, mode),
        ),
        Divider(color: t.extras.cardHeaderBorder, height: 12),
        FutureBuilder<_SecuritySummary>(
          future: _securitySummary,
          builder:
              (BuildContext context, AsyncSnapshot<_SecuritySummary> snapshot) {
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
            final _SecuritySummary summary =
                snapshot.data ?? _SecuritySummary.empty;
            return Column(
              children: <Widget>[
                if (summary.hasPin)
                  _ActionRow(
                    key: const Key('security_pin_toggle'),
                    tokens: t,
                    icon: Icons.lock_outline,
                    title: _s.pinOn,
                    trailing: _s.pinActiveStatus,
                    onTap: () => _confirmRemovePin(t),
                  ),
                _ActionRow(
                  key: const Key('security_timeout'),
                  tokens: t,
                  icon: Icons.timer_outlined,
                  title: _s.backgroundLock,
                  trailing: _timeoutLabel(summary.timeout),
                  onTap: () => _showTimeoutDialog(t, security, summary.timeout),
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
        _ActionRow(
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
        _ActionRow(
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
      context.read<LockBloc>().add(LockPinCreated(pin));
      _refreshSecuritySummary();
    }
    // PIN, cihaz kilidine geçerken veya kapatırken kurtarma amacıyla korunur.
    context.read<LockBloc>().add(LockModeSelected(mode));
    _showMessage(ls.lockChanged);
  }

  Future<void> _startSafeMode(ThemeTokens t) async {
    final bool? ok = await showMemoriaDialog<bool>(
      context: context,
      tokens: t,
      semanticLabel: _s.safeModeTitle,
      builder: (BuildContext context) => _ConfirmDialog(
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
        context
            .read<ThemeBloc>()
            .add(const ThemeSelected(AppConstants.defaultThemeId));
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
        builder: (BuildContext context) => _PinPromptDialog(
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
      builder: (BuildContext context) => _ConfirmDialog(
        tokens: t,
        title: _s.removePinQuestion,
        confirmLabel: _s.remove,
        cancelLabel: _s.cancel,
      ),
    );
    if (ok == true && mounted) {
      context.read<LockBloc>().add(const LockPinCleared());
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
      builder: (BuildContext context) => _OptionsDialog(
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
    if (choice == null) return;
    await security.setLockTimeout(Duration(minutes: choice));
    _refreshSecuritySummary();
  }

  // ---------------------------------------------------------------------------
  // Island 4 — Yardım & Hakkında
  // ---------------------------------------------------------------------------

  Widget _aboutIsland(ThemeTokens t) {
    return _Island(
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
                border: Border.all(color: t.accentStrong.withOpacity(0.35)),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: t.highlight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.explore_outlined,
                      size: 17,
                      color: Colors.white,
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
              '${AppConstants.appName} ${AppConstants.legacyVersionLabel}',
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
                color: t.highlight,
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

// -----------------------------------------------------------------------------
// Shared pieces
// -----------------------------------------------------------------------------

/// Vite `AppLockSettings.jsx` — off / device / pin radyo ızgarası.
class _LockModeSelector extends StatelessWidget {
  const _LockModeSelector({
    required this.tokens,
    required this.strings,
    required this.mode,
    required this.deviceAvailable,
    required this.onSelect,
  });

  final ThemeTokens tokens;
  final LockStrings strings;
  final LockMode mode;
  final bool deviceAvailable;
  final ValueChanged<LockMode> onSelect;

  String get _hint => switch (mode) {
        LockMode.off => strings.pinDisabledHint,
        LockMode.device =>
          deviceAvailable ? strings.lockDeviceHint : strings.lockBrowser,
        LockMode.pin => strings.lockPinHint,
      };

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = tokens;
    final List<(LockMode, String, String, IconData)> options =
        <(LockMode, String, String, IconData)>[
      (
        LockMode.off,
        strings.lockOff,
        strings.pinDisabledHint,
        Icons.lock_open_outlined
      ),
      (
        LockMode.device,
        strings.lockDevice,
        deviceAvailable ? strings.lockDeviceHint : strings.lockBrowser,
        Icons.fingerprint
      ),
      (LockMode.pin, strings.lockPin, strings.lockPinHint, Icons.lock_outline),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          strings.appLock,
          style: TextStyle(
            color: t.secondaryText,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            for (final (LockMode key, String label, String hint, IconData icon)
                in options)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _LockModeTile(
                    tokens: t,
                    key: Key('lock_mode_${key.value}'),
                    label: label,
                    hint: hint,
                    icon: icon,
                    selected: mode == key,
                    disabled: key == LockMode.device && !deviceAvailable,
                    onTap: () => onSelect(key),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 30),
          child: Text(
            _hint,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: t.secondaryText,
              fontSize: 11,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}

class _LockModeTile extends StatelessWidget {
  const _LockModeTile({
    super.key,
    required this.tokens,
    required this.label,
    required this.hint,
    required this.icon,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });

  final ThemeTokens tokens;
  final String label;
  final String hint;
  final IconData icon;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = tokens;
    return Opacity(
      opacity: disabled ? 0.5 : 1,
      child: Material(
        color: selected ? t.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: disabled
              ? null
              : () {
                  MemoriaFeedback.selection();
                  onTap();
                },
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 88),
                padding: const EdgeInsets.fromLTRB(5, 10, 5, 9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                        selected ? t.accentStrong : t.extras.cardHeaderBorder,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: selected ? t.accentSoft : t.cardBg,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        icon,
                        size: 18,
                        color: selected ? t.accentStrong : t.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 7),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 32),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(
                          color: selected ? t.accentStrong : t.entryText,
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Vite `AppLockSettings.jsx:109` — seçili radyo noktası.
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? t.accentStrong : Colors.transparent,
                    border: Border.all(
                      color: selected ? t.accentStrong : t.navBorder,
                      width: 2,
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
}

class _Header extends StatelessWidget {
  const _Header({
    required this.tokens,
    required this.title,
    required this.closeLabel,
    required this.onClose,
  });

  final ThemeTokens tokens;
  final String title;
  final String closeLabel;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: tokens.extras.cardHeaderBorder),
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: tokens.accentSoft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tokens.extras.modalBorder),
            ),
            child: Icon(
              Icons.settings_outlined,
              size: 18,
              color: tokens.accentStrong,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: tokens.extras.modalText,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
          SizedBox(
            width: MemoriaGeometry.modalCloseHit,
            height: MemoriaGeometry.modalCloseHit,
            child: IconButton(
              key: const Key('settings_close'),
              padding: EdgeInsets.zero,
              tooltip: closeLabel,
              onPressed: onClose,
              icon: Icon(
                Icons.close_rounded,
                size: 20,
                color: tokens.foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Island extends StatelessWidget {
  const _Island({
    required this.tokens,
    required this.icon,
    required this.label,
    required this.children,
  });

  final ThemeTokens tokens;
  final IconData icon;
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: tokens.entryBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.extras.cardHeaderBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: tokens.accentSoft,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(icon, size: 12, color: tokens.accentStrong),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    color: tokens.secondaryText,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.theme,
    required this.tokens,
    required this.strings,
    required this.selected,
    required this.unlocked,
  });

  final ThemeTokens theme;
  final ThemeTokens tokens;
  final AppStrings strings;
  final bool selected;
  final bool unlocked;

  static IconData _iconFor(String id) => switch (id) {
        'light' => Icons.wb_sunny_outlined,
        'dim' => Icons.dark_mode_outlined,
        'midnight' => Icons.nightlight_round,
        'glass' => Icons.blur_on_rounded,
        'sage' => Icons.forest_outlined,
        'blossom' => Icons.local_florist_outlined,
        _ => Icons.palette_outlined,
      };

  @override
  Widget build(BuildContext context) {
    const double radius = MemoriaGeometry.modalRadiusCompact * .6;
    return Semantics(
      button: true,
      selected: selected,
      label: strings.themeLabel(theme.id),
      child: Material(
        color: selected ? tokens.accentSoft : tokens.cardBg,
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
          key: Key('theme_${theme.id}'),
          borderRadius: BorderRadius.circular(radius),
          onTap: () {
            MemoriaFeedback.selection();
            if (unlocked) {
              context.read<ThemeBloc>().add(ThemeSelected(theme.id));
            } else {
              _showRewardDialog(context);
            }
          },
          child: Container(
            constraints: const BoxConstraints(
              minHeight: MemoriaGeometry.minimumTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: selected
                    ? tokens.accentStrong
                    : tokens.extras.cardHeaderBorder,
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  _iconFor(theme.id),
                  size: 14,
                  color: selected ? tokens.accentStrong : tokens.secondaryText,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    strings.themeLabel(theme.id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? tokens.accentStrong : tokens.entryText,
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (!unlocked)
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 12,
                    color: tokens.secondaryText,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showRewardDialog(BuildContext context) async {
    final bool? watch = await showMemoriaDialog<bool>(
      context: context,
      tokens: tokens,
      semanticLabel: strings.lockedThemeTitle(strings.themeLabel(theme.id)),
      builder: (BuildContext context) => _ConfirmDialog(
        tokens: tokens,
        title: strings.lockedThemeTitle(strings.themeLabel(theme.id)),
        body: strings.rewardBody,
        confirmLabel: strings.watchReward,
        cancelLabel: strings.cancel,
        confirmKey: const Key('reward_unlock'),
      ),
    );
    if (watch != true || !context.mounted) return;
    final AdRepository ads = context.read<AdRepository>();
    final bool rewarded = await ads.showRewarded();
    if (!context.mounted) return;
    if (!rewarded) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.rewardFailed)),
      );
      return;
    }
    final ThemeBloc bloc = context.read<ThemeBloc>();
    bloc.add(ThemeRewardGranted(theme.id));
    bloc.add(ThemeSelected(theme.id));
  }
}

class _LanguageChip extends StatelessWidget {
  const _LanguageChip({
    required this.code,
    required this.label,
    required this.tokens,
    required this.selected,
    required this.onTap,
  });

  final String code;
  final String label;
  final ThemeTokens tokens;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const double radius = MemoriaGeometry.modalRadiusCompact * .5;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? tokens.accentSoft : tokens.cardBg,
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
          key: Key('language_$code'),
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: MemoriaGeometry.minimumTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: selected
                    ? tokens.accentStrong
                    : tokens.extras.cardHeaderBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? tokens.accentStrong : tokens.entryText,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                if (selected) ...<Widget>[
                  const SizedBox(width: 5),
                  Icon(
                    Icons.check_rounded,
                    size: 13,
                    color: tokens.accentStrong,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    super.key,
    required this.tokens,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final ThemeTokens tokens;
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = tokens;
    const double radius = MemoriaGeometry.modalRadiusCompact * .6;
    return Semantics(
      container: true,
      toggled: value,
      label: label,
      child: ConstrainedBox(
        constraints:
            const BoxConstraints(minHeight: MemoriaGeometry.minimumTouchTarget),
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 17, color: t.secondaryText),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(color: t.entryText, fontSize: 13),
                  ),
                ),
                ExcludeSemantics(
                  child: Switch.adaptive(
                    value: value,
                    activeColor: t.highlight,
                    activeTrackColor: t.highlight.withOpacity(.45),
                    inactiveThumbColor: t.secondaryText.withOpacity(.85),
                    inactiveTrackColor:
                        t.extras.cardHeaderBorder.withOpacity(.8),
                    onChanged: (_) => onChanged(!value),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    super.key,
    required this.tokens,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final ThemeTokens tokens;
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool tappable = onTap != null;
    const double radius = MemoriaGeometry.modalRadiusCompact * .5;
    return Material(
      color: Colors.transparent,
      child: Semantics(
        button: tappable,
        enabled: tappable,
        label: title,
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: MemoriaGeometry.minimumTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Row(
                children: <Widget>[
                  Icon(icon, size: 17, color: tokens.highlight),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          style: TextStyle(
                            color: tokens.entryText,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (subtitle != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              subtitle!,
                              style: TextStyle(
                                color: tokens.secondaryText,
                                fontSize: 11,
                                height: 1.35,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (trailing != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        trailing!,
                        style: TextStyle(
                          color: tokens.secondaryText,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (onTap != null)
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: tokens.secondaryText,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PurchaseSection extends StatelessWidget {
  const _PurchaseSection({required this.tokens, required this.strings});

  final ThemeTokens tokens;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final IapRepository iap = context.read<IapRepository>();
    return StreamBuilder<Set<String>>(
      stream: iap.purchased,
      initialData: iap.purchasedSkus,
      builder: (BuildContext context, AsyncSnapshot<Set<String>> snapshot) {
        final Set<String> purchased = snapshot.data ?? <String>{};
        return Column(
          children: <Widget>[
            for (final String sku in AdConstants.premiumSkus)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.workspace_premium_outlined,
                      size: 15,
                      color: tokens.secondaryText,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        sku == AdConstants.sageSku
                            ? strings.sageTheme
                            : strings.blossomTheme,
                        style: TextStyle(
                          color: tokens.entryText,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    if (purchased.contains(sku))
                      Icon(
                        Icons.check_circle,
                        size: 16,
                        color: tokens.highlight,
                      )
                    else
                      TextButton(
                        key: Key('buy_button_$sku'),
                        onPressed: () => iap.buy(sku),
                        child: Text(
                          strings.buy,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('iap_restore'),
                onPressed: () => iap.restore(),
                icon: Icon(
                  Icons.restore_rounded,
                  size: 15,
                  color: tokens.highlight,
                ),
                label: Text(
                  strings.restorePurchases,
                  style: TextStyle(fontSize: 12, color: tokens.highlight),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({
    required this.tokens,
    required this.title,
    this.body,
    required this.confirmLabel,
    required this.cancelLabel,
    this.confirmKey,
  });

  final ThemeTokens tokens;
  final String title;
  final String? body;
  final String confirmLabel;
  final String cancelLabel;
  final Key? confirmKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          style: TextStyle(
            color: tokens.extras.modalText,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (body != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            body!,
            style: TextStyle(
              color: tokens.extras.modalSubtext,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(cancelLabel),
            ),
            const SizedBox(width: 4),
            FilledButton(
              key: confirmKey,
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        ),
      ],
    );
  }
}

class _PinPromptDialog extends StatefulWidget {
  const _PinPromptDialog({
    required this.tokens,
    required this.title,
    required this.hint,
    required this.cancelLabel,
    required this.saveLabel,
  });

  final ThemeTokens tokens;
  final String title;
  final String hint;
  final String cancelLabel;
  final String saveLabel;

  @override
  State<_PinPromptDialog> createState() => _PinPromptDialogState();
}

class _PinPromptDialogState extends State<_PinPromptDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _valid = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final String value = _controller.text.trim();
    if (RegExp(r'^\d{4,8}$').hasMatch(value)) {
      Navigator.of(context).pop<String>(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = widget.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          widget.title,
          style: TextStyle(
            color: t.extras.modalText,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('security_pin_input'),
          controller: _controller,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(8),
          ],
          onChanged: (String value) {
            final bool valid = RegExp(r'^\d{4,8}$').hasMatch(value.trim());
            if (valid != _valid) setState(() => _valid = valid);
          },
          onSubmitted: (_) => _submit(),
          style: TextStyle(color: t.extras.modalInputText),
          cursorColor: t.highlight,
          decoration: InputDecoration(
            labelText: widget.hint,
            filled: true,
            fillColor: t.extras.modalInputBg,
            labelStyle: TextStyle(color: t.extras.modalSubtext),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: t.extras.modalInputBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: t.highlight, width: 1.2),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(widget.cancelLabel),
            ),
            const SizedBox(width: 4),
            FilledButton(
              key: const Key('security_pin_save'),
              onPressed: _valid ? _submit : null,
              child: Text(widget.saveLabel),
            ),
          ],
        ),
      ],
    );
  }
}

class _OptionsDialog extends StatelessWidget {
  const _OptionsDialog({
    required this.tokens,
    required this.title,
    required this.current,
    required this.options,
  });

  final ThemeTokens tokens;
  final String title;
  final int current;
  final Map<int, String> options;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          style: TextStyle(
            color: tokens.extras.modalText,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        for (final MapEntry<int, String> option in options.entries)
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => Navigator.of(context).pop<int>(option.key),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        option.value,
                        style: TextStyle(
                          color: tokens.extras.modalText,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    if (option.key == current)
                      Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: tokens.highlight,
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SecuritySummary {
  const _SecuritySummary({required this.hasPin, required this.timeout});

  final bool hasPin;
  final Duration timeout;

  static const _SecuritySummary empty =
      _SecuritySummary(hasPin: false, timeout: Duration.zero);
}
