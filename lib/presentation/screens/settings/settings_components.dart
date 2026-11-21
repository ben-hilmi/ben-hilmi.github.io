import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/ad_constants.dart';
import '../../../core/constants/memoria_geometry.dart';
import '../../../core/constants/theme_extras.dart';
import '../../../core/constants/theme_tokens.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/i18n/v120_copy.dart';
import '../../../core/i18n/lock_strings.dart';
import '../../../core/utils/memoria_feedback.dart';
import '../../../domain/repositories/ad_repository.dart';
import '../../../domain/repositories/iap_repository.dart';
import '../../blocs/lock/lock_mode.dart';
import '../../blocs/theme/theme_bloc.dart';
import '../../blocs/theme/theme_event.dart';
import '../../modals/app_dialog.dart';

/// Güvenlik özet verisi.
class SecuritySummary {
  const SecuritySummary({required this.hasPin, required this.timeout});

  final bool hasPin;
  final Duration timeout;

  static const SecuritySummary empty = SecuritySummary(
    hasPin: false,
    timeout: Duration.zero,
  );
}

/// Modal başlığı.
class SettingsHeader extends StatelessWidget {
  const SettingsHeader({
    super.key,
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

/// Ayarlar adası (kapsayıcı kart).
class SettingsIsland extends StatelessWidget {
  const SettingsIsland({
    super.key,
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
                    if (!unlocked)
                      Text(
                        V120Copy(strings.language).livePreview,
                        style: TextStyle(
                          color: theme.secondaryText,
                          fontSize: 10,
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(strings.rewardFailed)));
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

/// Anahtar (Switch) satırı.
class SettingsToggleRow extends StatelessWidget {
  const SettingsToggleRow({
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
        constraints: const BoxConstraints(
          minHeight: MemoriaGeometry.minimumTouchTarget,
        ),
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
                    activeThumbColor: t.highlight,
                    activeTrackColor: t.highlight.withValues(alpha: .45),
                    inactiveThumbColor: t.secondaryText.withValues(alpha: .85),
                    inactiveTrackColor: t.extras.cardHeaderBorder.withValues(
                      alpha: .8,
                    ),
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

/// İşlem (Aksiyon) satırı.
class SettingsActionRow extends StatelessWidget {
  const SettingsActionRow({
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

/// Uygulama içi satın alma bölümü.
class SettingsPurchaseSection extends StatelessWidget {
  const SettingsPurchaseSection({
    super.key,
    required this.tokens,
    required this.strings,
    this.themeId,
    this.onWatchReward,
  });

  final ThemeTokens tokens;
  final AppStrings strings;
  final String? themeId;
  final VoidCallback? onWatchReward;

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
            if (onWatchReward != null)
              TextButton.icon(
                key: const Key('reward_unlock'),
                onPressed: onWatchReward,
                icon: const Icon(Icons.play_circle_outline),
                label: Text(strings.watchReward),
              ),
            for (final String sku in AdConstants.premiumSkus.where(
              (String sku) =>
                  themeId == null || AdConstants.themeIdForSku(sku) == themeId,
            ))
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

/// Onay diyaloğu.
class SettingsConfirmDialog extends StatelessWidget {
  const SettingsConfirmDialog({
    super.key,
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

/// PIN alma diyaloğu.
class SettingsPinPromptDialog extends StatefulWidget {
  const SettingsPinPromptDialog({
    super.key,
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
  State<SettingsPinPromptDialog> createState() =>
      _SettingsPinPromptDialogState();
}

class _SettingsPinPromptDialogState extends State<SettingsPinPromptDialog> {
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

/// Zaman aşımı seçim diyaloğu.
class SettingsOptionsDialog extends StatelessWidget {
  const SettingsOptionsDialog({
    super.key,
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
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 4,
                ),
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
