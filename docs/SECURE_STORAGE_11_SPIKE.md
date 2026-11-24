# flutter_secure_storage 11.x spike planı

## Mevcut durum

- `pubspec.yaml`: `flutter_secure_storage: ^10.3.4`
- `pubspec.lock`: `10.3.4` (+ darwin/linux/platform_interface/web/windows
  transitive paketleri)
- `.github/dependabot.yml`: major sürüm PR'ları bilinçli olarak ignore ediliyor.
- Üretim kullanımı tek dosyada: `lib/data/datasources/secure_storage.dart`.
  `AndroidOptions(resetOnError: false)` korunuyor.
- Kritik değerler: `diary_pin_hash`, `memoria_crypto_memoria_day_key_v2`,
  `memoria_iap_integrity_key_v1`.

## Neden hemen yükseltmiyoruz?

Dart API yüzeyi küçük olsa da 11.x, v10'da deprecated olan algoritmaları
kaldırır ve 9→11 atlamalarında sessiz secret kaybı raporları vardır. Ayrıca
11.x Android `compileSdk` gereksinimini 37'ye çıkarır; proje şu anda API 36
ile doğrulanmış durumdadır. Unit testler `InMemoryKeyStore` kullandığı için
native migrasyon davranışını hiçbir CI testi görmez.

## Spike kapsamı (2 mühendis-günü, ayrı branch)

1. **API/compile pass:** `spike/fss-11` branch'inde 11.x'e bump,
   `flutter pub get`, `flutter analyze`, `flutter test`, release AAB build.
   Bunlar geçmek zorunda olsa da tek başına migrasyon güvenliği kanıtı değildir.
2. **Veri koruma pass (Android):** 10.3.4 ile gerçek/emüle cihazda PIN hash,
   day key ve IAP integrity key seed'lenir. Aynı signing key ve veriyle 11.x
   build `adb install -r` ile kurulur. Eski PIN ile açılış, şifreli günlerin
   deşifresi, IAP restore ve logcat'te `BadPaddingException`/sessiz reset
   kontrol edilir. `resetOnError: false` aynen korunur.
3. **Toolchain:** `compileSdk 36 → 37`, AGP 9.3.1 / Kotlin 2.4.20 / JDK 17
   uyumluluğu ve 16 KB ELF hizası yeniden doğrulanır. Golden etkisi varsa
   toolchain değişikliğiyle aynı PR'da yenilenir.
4. **Diğer katmanlar:** macOS'ta `pod install` + iOS build/Keychain kontrolü;
   Tier 2 için web/linux/windows smoke build sonuçları kaydedilir.
5. **Karar artifact'ı:** Sürümler, komutlar, cihaz API seviyeleri, logcat
   özetleri, geçme/kalma kriterleri ve rollback planı bu dosyaya eklenir.

## Go / no-go

- **No-go:** PIN hash veya day key kaybı, `resetOnError: false` semantics'inin
  korunamaması veya toolchain uyumluluğunun sağlanamaması. Bu durumda 10.3.4
  kalınır ve Dependabot ignore gerekçesi güncellenir.
- **Go:** Sabit sürüm pin'i, lock güncellemesi, toolchain/golden uyumu ve
  cihaz tabanlı migration harness'i aynı PR'da gelir.

Bu spike tamamlanana kadar `dependabot.yml` ignore kuralı yürürlüktedir.
