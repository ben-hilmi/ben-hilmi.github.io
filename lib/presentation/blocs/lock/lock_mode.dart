/// Vite `AppLockSettings.jsx` — `MODES = ["off", "device", "pin"]`.
enum LockMode {
  off('off'),
  device('device'),
  pin('pin');

  const LockMode(this.value);

  final String value;

  static LockMode fromValue(String? value) => switch (value) {
        'device' => LockMode.device,
        'pin' => LockMode.pin,
        _ => LockMode.off,
      };
}
