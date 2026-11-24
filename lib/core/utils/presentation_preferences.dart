import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';
import '../constants/theme_tokens.dart';
import '../../data/datasources/preferences.dart';

abstract final class PresentationPreferences {
  static final ValueNotifier<String> noteAppearance = ValueNotifier<String>(
    'framed',
  );
  static final ValueNotifier<ThemeTokens?> themePreview =
      ValueNotifier<ThemeTokens?>(null);
  static Future<void> load(PreferencesStore preferences) async {
    noteAppearance.value =
        await preferences.read(AppConstants.prefNoteAppearance) == 'plain'
        ? 'plain'
        : 'framed';
  }

  static Future<void> setNoteAppearance(
    PreferencesStore preferences,
    String value,
  ) async {
    final String mode = value == 'plain' ? 'plain' : 'framed';
    await preferences.write(AppConstants.prefNoteAppearance, mode);
    noteAppearance.value = mode;
  }

  static void reset() {
    noteAppearance.value = 'framed';
    themePreview.value = null;
  }
}
