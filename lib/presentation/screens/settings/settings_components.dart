import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/ad_constants.dart';
import '../../../core/constants/memoria_geometry.dart';
import '../../../core/constants/theme_extras.dart';
import '../../../core/constants/theme_tokens.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/i18n/lock_strings.dart';
import '../../../core/i18n/v120_copy.dart';
import '../../../core/utils/memoria_feedback.dart';
import '../../../domain/repositories/ad_repository.dart';
import '../../../domain/repositories/iap_repository.dart';
import '../../blocs/lock/lock_mode.dart';
import '../../blocs/theme/theme_bloc.dart';
import '../../blocs/theme/theme_event.dart';
import '../../modals/app_dialog.dart';

part 'settings_appearance_controls.dart';
part 'settings_purchase.dart';
part 'settings_lock_controls.dart';
part 'settings_dialogs.dart';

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
                    activeThumbColor: t.id == 'blossom'
                        ? t.foreground
                        : t.highlight,
                    activeTrackColor:
                        (t.id == 'blossom' ? t.foreground : t.highlight)
                            .withValues(alpha: .45),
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
