sealed class ThemeEvent {
  const ThemeEvent();
}

final class ThemeStarted extends ThemeEvent {
  const ThemeStarted();
}

final class ThemeLanguageChanged extends ThemeEvent {
  const ThemeLanguageChanged(this.language);

  final String language;
}

final class ThemeSelected extends ThemeEvent {
  const ThemeSelected(this.id);

  final String id;
}

final class ThemeRewardGranted extends ThemeEvent {
  const ThemeRewardGranted(this.id);

  final String id;
}
