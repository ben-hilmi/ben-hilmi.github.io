import '../../core/constants/theme_tokens.dart';

/// Tema seçimi ve premium yetki sözleşmesi (PRD v3 §9.2 / §12.3).
abstract interface class ThemeRepository {
  ThemeTokens get current;

  /// Tüm ödüllerin en geç bitiş zamanı (özet).
  DateTime? get rewardUntil;

  /// Tema başına ödül bitiş zamanı (AAB: `memoria_<theme>_reward_until_v1`).
  DateTime? rewardUntilFor(String id);

  Set<String> get purchasedThemeIds;

  Stream<ThemeTokens> watchSelected();

  /// Premium tema kilitliyse `StateError` fırlatır.
  Future<void> select(String id);

  bool isPremium(String id);
  bool isUnlocked(String id);

  /// IAP stream'inden gelen kalıcı satın alımları uygular.
  Future<void> setPurchasedThemeIds(Set<String> ids);

  /// 1 rewarded ödülü → 7 gün geçici erişim.
  Future<void> grantRewardedAccess(String id, {DateTime? now});

  Future<void> close();
}
