part of '../settings_screen.dart';

extension _SettingsAppearance on _SettingsScreenState {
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
              fontSize: 13,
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
            style: TextStyle(color: t.secondaryText, fontSize: 11, height: 1.5),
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
            fontSize: 13,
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
            fontSize: 13,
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
              _selectLanguage(code);
              widget.onLanguageChanged?.call(code);
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              for (final String code in AppConstants.supportedLanguages)
                PopupMenuItem<String>(
                  key: Key('language_$code'),
                  value: code,
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.language_rounded,
                        size: 18,
                        color: t.secondaryText,
                      ),
                      const SizedBox(width: 10),
                      Text(AppStrings.languageName(code)),
                      const Spacer(),
                      if (code == _language)
                        Icon(Icons.check, size: 16, color: t.foreground),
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
                  Icon(
                    Icons.language_rounded,
                    size: 18,
                    color: t.secondaryText,
                  ),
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
        Divider(color: t.extras.cardHeaderBorder, height: 12),
        SettingsActionRow(
          key: const Key('settings_daily_reminder_time'),
          tokens: t,
          icon: Icons.schedule_outlined,
          title: _s.reminderDailyTime,
          trailing: _dailyReminderTime,
          onTap: () => _pickReminderTime(daily: true),
        ),
        SettingsActionRow(
          key: const Key('settings_past_reminder_time'),
          tokens: t,
          icon: Icons.history_rounded,
          title: _s.reminderPastTime,
          trailing: _pastReminderTime,
          onTap: () => _pickReminderTime(daily: false),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Island 3 — Gizlilik & Güvenlik
  // ---------------------------------------------------------------------------
}
