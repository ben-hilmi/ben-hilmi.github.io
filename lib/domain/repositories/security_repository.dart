/// PIN / biyometri / arka plan kilidi sözleşmesi (PRD v3 §6.2 / §6.4).
abstract interface class SecurityRepository {
  Future<void> initialize();

  Future<bool> hasPin();
  Future<void> setPin(String pin);
  Future<bool> verifyPin(String pin);
  Future<void> clearPin();

  Future<bool> isBiometricAvailable();

  /// [biometricOnly] PIN modunda cihaz PIN/deseninin uygulama kilidini
  /// atlatmasını engeller. Device modunda varsayılan `false` kalır.
  Future<bool> authenticateBiometric({
    bool biometricOnly = false,
    String? localizedReason,
  });

  Future<bool> isLockoutActive();
  Future<Duration?> remainingLockout();

  Future<Duration> lockTimeout();
  Future<void> setLockTimeout(Duration duration);

  void markBackgrounded();

  /// [lockEnabled] kilit modunun açık olup olmadığı (device/pin).
  ///
  /// Cihaz kilidi PIN olmadan da geçerli olduğu için PIN varlığı burada
  /// koşul olarak kullanılmaz; kararı çağıran verir.
  Future<bool> shouldLockOnResume({required bool lockEnabled});
}
