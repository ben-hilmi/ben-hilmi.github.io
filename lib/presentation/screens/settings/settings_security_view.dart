part of '../settings_screen.dart';

extension _SettingsSecurity on _SettingsScreenState {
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
          onCompleted: widget.onCadenceAction,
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
    _restoreFeedbackToggles();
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
}
