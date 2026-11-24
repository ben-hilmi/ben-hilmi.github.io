import '../constants/app_constants.dart';
import '../constants/crypto_constants.dart';
import '../utils/memoria_feedback.dart';
import '../utils/presentation_preferences.dart';
import '../../data/datasources/preferences.dart';

/// PRD v3 §14 — Güvenli Mod.
///
/// Yalnızca [AppConstants.safeModeKeys] listesindeki görsel tercihleri siler.
/// Günlük verileri, Keystore anahtarını, fotoğrafları, PIN'i, satın alımları,
/// `themeRewardUntil` ve migrasyon bayrağını **asla** dokunmaz.
class SafeModeService {
  SafeModeService(this.preferences);

  final PreferencesStore preferences;

  /// Sıfırlanan anahtarların kopyası (test ve UI geri bildirimi için).
  List<String> get resetKeys =>
      List<String>.unmodifiable(AppConstants.safeModeKeys);

  /// Korunan anahtarlar — bunlara asla yazılmaz / silinmez.
  static const List<String> protectedKeys = <String>[
    AppConstants.prefMigratedV3,
    AppConstants.prefLegacyMigrationComplete,
    ...AppConstants.prefRewardUntilKeys,
    AppConstants.prefLockTimeout,
    CryptoConstants.pinHashStorageKey,
    CryptoConstants.legacyPinStorageKey,
    CryptoConstants.pinRetryAtKey,
    'memoria_pin_attempts',
    CryptoConstants.legacyLocalEntriesKey,
    CryptoConstants.legacyEncryptedDaysStore,
  ];

  Future<void> reset({Future<void> Function()? afterReset}) async {
    for (final String key in AppConstants.safeModeKeys) {
      await preferences.remove(key);
    }
    resyncStaticState();
    await afterReset?.call();
  }

  /// Crash sonrası bellek-içi statik görsel/geri bildirim durumlarını sıfırlar.
  static void resyncStaticState() {
    MemoriaFeedback.enabled = true;
    MemoriaFeedback.soundEnabled = true;
    PresentationPreferences.reset();
  }
}
