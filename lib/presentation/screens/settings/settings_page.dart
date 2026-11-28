import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/theme_tokens.dart';
import '../../../core/utils/presentation_preferences.dart';
import '../../blocs/theme/theme_bloc.dart';
import '../settings_screen.dart';

/// Ayarlar için gerçek sayfa route'u.
///
/// Daha önce `showMemoriaDialog` içinde açılıyordu; dil/kilit/reklam
/// pencereleri dialog'un üstüne biniyordu ve sistem Back yalnızca en üst
/// paneli kapatıyordu. Route, kendi `Scaffold` kabuğuyla tek bir gezinme
/// girdisi sağlar; `SettingsScreen` yalnızca panel içeriğini üretir.
class SettingsPage extends StatelessWidget {
  const SettingsPage({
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
  final VoidCallback? onCadenceAction;
  final VoidCallback? onReminderTimesChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeTokens selected = context.watch<ThemeBloc>().state.tokens;
    return ValueListenableBuilder<ThemeTokens?>(
      valueListenable: PresentationPreferences.themePreview,
      builder: (BuildContext context, ThemeTokens? preview, Widget? _) {
        // Kilitli tema önizlemesi modal kabuğunda canlı izlenirdi; sayfa
        // route'unda da aynı belirteçleri kullanılır.
        final ThemeTokens t = preview ?? selected;
        return Scaffold(
          key: const Key('settings_page_scaffold'),
          backgroundColor: t.appBg,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth < 520
                          ? constraints.maxWidth
                          : 520,
                    ),
                    child: SettingsScreen(
                      currentLanguage: currentLanguage,
                      onOpenGuide: onOpenGuide,
                      onLanguageChanged: onLanguageChanged,
                      onCadenceAction: onCadenceAction,
                      onReminderTimesChanged: onReminderTimesChanged,
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
