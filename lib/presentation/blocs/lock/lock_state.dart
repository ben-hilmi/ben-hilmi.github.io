import 'lock_mode.dart';

enum LockStatus { unknown, unlocked, locked, initFailed }

class LockState {
  const LockState({
    required this.status,
    this.mode = LockMode.off,
    this.error,
    this.remainingLockout,
    this.biometricsAvailable = false,
  });

  final LockStatus status;
  final LockMode mode;
  final String? error;
  final Duration? remainingLockout;
  final bool biometricsAvailable;

  /// Başlatmanın sonuçlandığını gösterir. `initFailed` da sonuçtur; rehber
  /// beklerken `unknown` dışındaki durumlarda sonsuza dek beklenmez.
  bool get isSettled => status != LockStatus.unknown;

  LockState copyWith({
    LockStatus? status,
    LockMode? mode,
    String? error,
    bool clearError = false,
    Duration? remainingLockout,
    bool clearLockout = false,
    bool? biometricsAvailable,
  }) {
    return LockState(
      status: status ?? this.status,
      mode: mode ?? this.mode,
      error: clearError ? null : (error ?? this.error),
      remainingLockout: clearLockout
          ? null
          : (remainingLockout ?? this.remainingLockout),
      biometricsAvailable: biometricsAvailable ?? this.biometricsAvailable,
    );
  }
}
