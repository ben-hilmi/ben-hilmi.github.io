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
    hint: previewing ? V120Copy(strings.language).livePreview : null,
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
                  ? theme.accentStrong
                  : tokens.extras.cardHeaderBorder,
              width: selected || previewing ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 32,
                alignment: Alignment.center,
                color: theme.highlight.withValues(alpha: .18),
                child: Icon(
                  _iconFor(theme.id),
                  color: theme.foreground,
                  size: 14,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  strings.themeLabel(theme.id),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.entryText,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, right: 6),
                child: Icon(
                  selected
                      ? Icons.check_circle
                      : previewing
                      ? Icons.visibility_outlined
                      : !unlocked
                      ? Icons.lock_outline
                      : Icons.circle_outlined,
                  size: 12,
                  color: selected || previewing
                      ? theme.foreground
                      : theme.secondaryText,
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
      MemoriaToastScope.show(
        context,
        strings.rewardFailed,
        type: MemoriaToastType.error,
      );
      return;
    }
    final ThemeBloc bloc = context.read<ThemeBloc>();
    bloc.add(ThemeRewardGranted(theme.id));
  }
}
