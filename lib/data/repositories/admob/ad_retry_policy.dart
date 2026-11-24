/// AdMob yükleme hataları için sabit retry politikası.
abstract final class AdRetryPolicy {
  static const int maxAttempts = 3;

  /// 0 → 5 sn, 1 → 15 sn, sonrası → 30 sn.
  static Duration delay(int attempt) => switch (attempt) {
    0 => const Duration(seconds: 5),
    1 => const Duration(seconds: 15),
    _ => const Duration(seconds: 30),
  };
}
