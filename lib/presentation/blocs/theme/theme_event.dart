sealed class ThemeEvent {
  const ThemeEvent();
}

final class ThemeStarted extends ThemeEvent {
  const ThemeStarted();
}

final class ThemeSelected extends ThemeEvent {
  const ThemeSelected(this.id);

  final String id;
}

final class ThemeRewardGranted extends ThemeEvent {
  const ThemeRewardGranted(this.id);

  final String id;
}
