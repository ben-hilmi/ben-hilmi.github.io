import 'dart:convert';

/// Kriptografik sabitler — v120 kaynak kodundan doğrulanmıştır.
///
/// UYARI: PRD v2'deki `600000` iterasyon ve sabit `memoria-encrypted:v1:...`
/// AAD değeri **yanlıştır** ve burada kullanılmaz.
abstract final class CryptoConstants {
  // PIN — pinSecurity.js:5
  static const int pinIterations = 210000;
  static const int pinSaltBytes = 16;
  static const int pinKeyBits = 256;
  static const String pinPrefix = 'pbkdf2';
  static const String pinHashStorageKey = 'diary_pin_hash';
  static const String legacyPinStorageKey = 'diary_pin';
  static const String pinRetryAtKey = 'memoria_pin_retry_at';

  /// Vite `pinSecurity.js:27` — hatalı deneme sayacının yayın anahtarı.
  static const String pinFailuresKey = 'memoria_pin_failures';

  /// Flutter'ın eski sürümlerinden tek seferlik migrasyon için.
  static const String legacyPinFailuresKey = 'memoria_pin_attempts';
  static const int maxPinAttempts = 5;
  static const Duration pinLockDuration = Duration(seconds: 30);

  // Günlük AES-GCM — secureStorage.js:18-21
  static const int dayVersion = 2;
  static const int aesKeyBytes = 32;
  static const int aesNonceBytes = 12;
  static const String androidProvider = 'android';
  static const String webProvider = 'web';

  /// AAD her zaman o günün `dateKey` değeridir. Sabit string kullanılmaz.
  static List<int> aadForDateKey(String dateKey) => utf8.encode(dateKey);

  /// Taslak/çöp extras zarfı için sabit AAD token'ı.
  ///
  /// Gün kayıtlarının AAD'si değişmez; bu token yalnızca meta içindeki
  /// şifreli extras zarfı içindir.
  static const String extrasAad = 'journal_extras_v1';
  static const int extrasEnvelopeVersion = 2;

  // Eski XOR katmanı — cryptoUtils.js
  static const String legacyXorKey = 'local_diary_user';
  static const String legacyLocalEntriesKey = 'diary_local_entries';
  static const String legacyEncryptedDaysStore = 'encrypted_days_v2';

  // Yedek sınırı — yayınlanan AAB `index-C9dYWbyD.js`: `var Ee=104857600`
  // ve `BACKUP_SIZE` denetimi. PRD'deki 256 MiB yanlıştır.
  static const int maxBackupBytes = 100 * 1024 * 1024;

  // Yedek geçmişi — Vite `utils/backupHistory.js`.
  static const String lastBackupKey = 'memoria_last_backup_at';

  /// Son kaydedilen yedek dosyasının adı, konumu ve boyutu (JSON).
  static const String lastBackupFileKey = 'memoria_last_backup_file';
}
