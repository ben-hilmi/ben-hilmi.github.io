import 'lock_mode.dart';

sealed class LockEvent {
  const LockEvent();
}

/// Vite `onSelectLockMode` — off / device / pin seçimi kalıcıya yazılır.
final class LockModeSelected extends LockEvent {
  const LockModeSelected(this.mode);

  final LockMode mode;
}

final class LockAppStarted extends LockEvent {
  const LockAppStarted();
}

final class LockPinSubmitted extends LockEvent {
  const LockPinSubmitted(this.pin);

  final String pin;
}

final class LockPinCreated extends LockEvent {
  const LockPinCreated(this.pin);

  final String pin;
}

final class LockPinCleared extends LockEvent {
  const LockPinCleared();
}

final class LockBiometricRequested extends LockEvent {
  const LockBiometricRequested();
}

final class LockAppBackgrounded extends LockEvent {
  const LockAppBackgrounded();
}

final class LockAppResumed extends LockEvent {
  const LockAppResumed();
}
