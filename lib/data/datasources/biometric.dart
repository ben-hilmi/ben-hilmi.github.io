import 'package:local_auth/local_auth.dart';

/// Biyometri sözleşmesi — testlerde taklit edilir.
abstract interface class BiometricAuthenticator {
  Future<bool> isAvailable();
  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  });
}

class LocalAuthBiometricAuthenticator implements BiometricAuthenticator {
  LocalAuthBiometricAuthenticator({LocalAuthentication? auth})
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      // Match v120: Android verifies its PIN/pattern/password as well as biometrics.
      return await _auth.isDeviceSupported();
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async {
    try {
      return await _auth.authenticate(
        localizedReason: localizedReason,
        biometricOnly: biometricOnly,
        persistAcrossBackgrounding: true,
      );
    } on Exception {
      return false;
    }
  }
}

class FakeBiometricAuthenticator implements BiometricAuthenticator {
  FakeBiometricAuthenticator({this.available = true, this.succeeds = true});

  bool available;
  bool succeeds;

  /// Testlerde PIN modunun biometricOnly kullandığını doğrulamak için.
  bool? lastBiometricOnly;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async {
    lastBiometricOnly = biometricOnly;
    return succeeds;
  }
}
