import '../../../core/constants/theme_tokens.dart';

class ThemeState {
  const ThemeState({
    required this.tokens,
    this.unlocked = const <String>{},
    this.message,
  });

  final ThemeTokens tokens;
  final Set<String> unlocked;
  final String? message;

  bool isUnlocked(String id) => unlocked.contains(id);

  ThemeState copyWith({
    ThemeTokens? tokens,
    Set<String>? unlocked,
    String? message,
    bool clearMessage = false,
  }) {
    return ThemeState(
      tokens: tokens ?? this.tokens,
      unlocked: unlocked ?? this.unlocked,
      message: clearMessage ? null : (message ?? this.message),
    );
  }
}
