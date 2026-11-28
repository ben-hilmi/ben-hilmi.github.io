part of 'settings_components.dart';

/// Kilit modu seçici.
class SettingsLockModeSelector extends StatelessWidget {
  const SettingsLockModeSelector({
    super.key,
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
            Icons.lock_open_outlined,
          ),
          (
            LockMode.device,
            strings.lockDevice,
            deviceAvailable ? strings.lockDeviceHint : strings.lockBrowser,
            Icons.fingerprint,
          ),
          (
            LockMode.pin,
            strings.lockPin,
            strings.lockPinHint,
            Icons.lock_outline,
          ),
        ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          strings.appLock,
          style: TextStyle(
            color: t.secondaryText,
            fontSize: 13,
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
                  MemoriaFeedback.kind(FeedbackKind.nav);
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
                    color: selected
                        ? t.accentStrong
                        : t.extras.cardHeaderBorder,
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
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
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
