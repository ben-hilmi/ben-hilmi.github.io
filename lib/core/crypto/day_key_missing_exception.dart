/// Şifreli gün kayıtları var ama gün anahtarı yok/geçersiz.
///
/// Bu durumda yeni anahtar üretmek kullanıcı verisini kalıcı olarak okunamaz
/// hale getirir. Depo yüklemeyi durdurur ve üst katmanın hata durumunu
/// göstermesine (yeniden deneme sunmasına) izin verir.
class DayKeyMissingException implements Exception {
  const DayKeyMissingException([
    this.message =
        'Encrypted day records exist but the day key is missing or invalid.',
  ]);

  final String message;

  @override
  String toString() => 'DayKeyMissingException: $message';
}
