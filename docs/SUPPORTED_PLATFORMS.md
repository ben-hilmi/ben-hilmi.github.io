# Desteklenen platformlar

Bu proje Flutter `create` ile tüm platform iskeletleri üreterek başlamıştır.
Klasörlerin varlığı tek başına yayın desteği anlamına gelmez. Aşağıdaki
matris, iddia edilen desteği ve CI doğrulamasını netleştirir.

| Katman | Platform | Destek iddiası | CI doğrulaması |
|---|---|---|---|
| 1 | Android (API 24+, `com.memoriacards.app`) | Tam: migration, ads, IAP, biometrics, reminders, release AAB | format, analyze, test+coverage, golden, release AAB |
| 1b | iOS 13+ | Defter/PIN/yedek/reklam/IAP/biyometri çalışır; legacy migration Android'e özeldir (iOS'ta kapalı) | `macos-latest` unsigned compile smoke + `tools/check_platform_support.dart` (plugin/izin/SDK) |
| 2 | Web, Linux, macOS | İskelet/best-effort; ads, IAP, biometrics ve migration garantisi yok; yayın yok | Destek matrisi bekçisi (`tools/check_platform_support.dart`) |
| 2b | Windows (x64) | Best-effort: defter, PIN ve yedek `sqflite_common_ffi` ile çalışır; reklam, IAP ve legacy migrasyon pasif; yayın yok | `windows-latest` compile smoke + matris bekçisi |

## Neden klasörler korunuyor?

- `.metadata` tüm platformlarıFlutter migrate kaydı olarak listeler.
- Eklenti kayıtları (`flutter_secure_storage`, `sqflite`, `google_mobile_ads`,
  `local_auth`, `in_app_purchase`) platform klasörlerine yazılır.
- PRD'de iOS birinci, masaüstü/web ikinci katman hedef olarak tanımlıdır.
- Silme işlemi `flutter migrate` ve eklenti kayıtlarını bozmadan yapılamaz;
  sıfır fayda karşılığında yüksek churn üretir.

## Windows notu

Windows için reklam, satın alma ve migrasyon çalışmaz. `google_mobile_ads`,
`in_app_purchase` ve `webview_flutter` eklentilerinin Windows kaydı yoktur;
bu yüzden `NoOpAdRepository` / `NoOpIapRepository` kullanılır ve migrasyon
zaten Android'e özeldir.

Defter, PIN ve yedek akışları çalışır: `sqflite_common_ffi` ile veritabanı FFI
üzerinden açılır (`lib/data/datasources/database_platform*.dart`). `pubspec.yaml`
içindeki `hooks.user_defines.sqlite3.source` ayarı sayesinde SQLite yalnızca
Windows için paketlenir; Android/iOS/Linux/macOS sistem SQLite'ını kullanır.
Böylece Android AAB'sine ekstra `libsqlite3.so` girmez (debug APK üzerinde
doğrulandı) ve mevcut 16 KB hizalama yapısı korunur.
`flutter_secure_storage_windows`, `local_auth_windows`, `file_picker`,
`image_picker_windows` ve `printing` kayıtları mevcuttur.

Görünüm: eski MSIX sürümündeki geniş masaüstü düzeni korunur. Pencere genişliği
≥ 1440 px olduğunda sol takvim, orta kart destesi ve sağ "anı seçkisi" paneli
yan yana görünür; 840–1440 px arasında takvim + kart, daha dar pencerelerde
tek panelli mobil düzen kullanılır. ≥ 1200 px'te eski MSIX'teki üst çubuk
(marka, ayarlar/takvim/arama/özet düğmeleri, Focus Mode anahtarı) görünür.
Odak modu açıldığında yan paneller kapanır ve yalnızca gün kartı kalır; tercih
`memoria_focus_mode` anahtarında saklanır, Safe Mode ile sıfırlanır. Bu davranış
platforma değil **genişliğe** dayalıdır, bu yüzden geniş tablet/web
pencerelerinde de aynı düzen oluşur.

Yerel derleme için **Visual Studio 2022 + "Desktop development with C++"**
workload'u gerekir (`flutter doctor` bunu doğrular). CI'da `windows-latest`
üzerinde compile smoke çalışır; ancak bu yalnızca derlendiğini gösterir,
App Store/Play Store benzeri bir yayın söz konusu değildir.

## iOS notu

iOS dağıtım hedefi Podfile ve Xcode projesinde **13.0** olarak eşitlenmiştir.
`GeneratedPluginRegistrant.m` içinde SQLite, WebView, AdMob, StoreKit IAP,
Keychain ve LocalAuth kayıtları mevcuttur. `Info.plist` AdMob App ID, Face ID,
ATT (`NSUserTrackingUsageDescription`) ve galeri (`NSPhotoLibraryUsageDescription`)
izinlerini içerir. `tools/check_platform_support.dart` bu dört kaydı/izni ve
SDK eşitliğini CI'da denetler.

Bundle kimliği **`com.memoriacards.memoriaFlutter`**'tır; App Store Connect'te
kayıtlı kimlikle aynı olmalıdır. Dağıtım için macOS, Xcode, CocoaPods
(`cd ios && pod install`) ve geçerli bir Apple Developer Team + provisioning
gerekir. CI yalnızca `--no-codesign` derleme doğrulaması yapar; imzalı IPA/TestFlight
yüklemesi manuel adımdır. Legacy migrasyon iOS'ta çalışmaz; iOS kullanıcıları
yeni defterle başlar veya Ayarlar → Yedekleme'den yedeğini içe aktarır.

## Kurallar

1. Platform klasörleri bu depoda **silinmez**; yalnızca destek seviyesi
   dokümante edilir.
2. Tier 2 için compile smoke job'ları eklenene kadar "çalışıyor" denmez.
   Windows'ta smoke vardır; ayrıca `tools/check_platform_support.dart` kapısı
   eklenti kayıtlarındaki sessiz değişiklikleri engeller.
3. `web/index.html` gibi stock şablon dosyaları, web yayınına karar verilmeden
   önce markalanmalıdır.
4. Bir platform resmen düşürülürse bu ayrı bir PR'da yapılır: `.metadata`
   bilinçli güncellenir, plugin registrations temizlenir ve bu doküman
   değiştirilir.
