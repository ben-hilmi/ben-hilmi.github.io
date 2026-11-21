part of 'settings_components.dart';

/// Tema kutucuğu.
class SettingsThemeTile extends StatelessWidget {
  const SettingsThemeTile({
    super.key,
    required this.theme,
    required this.tokens,
    required this.strings,
    required this.selected,
    required this.unlocked,
    this.onTap,
    this.previewing = false,
  });

  final ThemeTokens theme;
  final ThemeTokens tokens;
  final AppStrings strings;
  final bool selected;
  final bool unlocked;
  final VoidCallback? onTap;
  final bool previewing;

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
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: strings.themeLabel(theme.id),
    child: Material(
      color: theme.cardBg,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('theme_${theme.id}'),
        onTap:
            onTap ??
            () {
              if (unlocked) {
                context.read<ThemeBloc>().add(ThemeSelected(theme.id));
              } else {
                _showRewardDialog(context);
              }
            },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected || previewing
                  ? tokens.highlight
                  : tokens.extras.cardHeaderBorder,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 36,
                alignment: Alignment.center,
                color: theme.highlight.withValues(alpha: .18),
                child: Icon(
                  _iconFor(theme.id),
                  color: theme.foreground,
                  size: 15,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      strings.themeLabel(theme.id),
                      maxLines: 2,
                      style: TextStyle(
                        color: theme.entryText,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Icon(
                  !unlocked
                      ? Icons.lock_outline
                      : selected
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                  size: 12,
                  color: selected ? tokens.highlight : theme.secondaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Future<void> _showRewardDialog(BuildContext context) async {
    final bool? watch = await showMemoriaDialog<bool>(
      context: context,
      tokens: tokens,
      semanticLabel: strings.lockedThemeTitle(strings.themeLabel(theme.id)),
      builder: (BuildContext context) => SettingsConfirmDialog(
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.rewardFailed)));
      return;
    }
    final ThemeBloc bloc = context.read<ThemeBloc>();
    bloc.add(ThemeRewardGranted(theme.id));
  }
}

/// Dil seçeneği çipi.
class SettingsLanguageChip extends StatelessWidget {
  const SettingsLanguageChip({
    super.key,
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
