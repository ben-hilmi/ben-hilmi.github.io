# Memoria Cards — Flutter (v120 uyumlu yeniden yazım)

React 19 + Capacitor 8 + Vite 8 (v120) uygulamasının Flutter karşılığı.
`PRD v3.0` (`memoria_flutter_prd_master.md`) kaynak şartnamedir.

## Kritik sabitler

| Alan | Değer |
|---|---|
| Android applicationId | `com.memoriacards.app` (Play Store güncellemesi için zorunlu) |
| versionCode / versionName | `121` / `12.1.0` (v120'den sonra ilk sürüm) |
| Yedek biçimi | Düz JSON — `memoria-full v1`, `memoria v2` (şifreli değil) |
| PIN | PBKDF2-HMAC-SHA256, 210.000 iterasyon, 16 bayt salt, 256-bit |
| Gün şifresi | AES-256-GCM, AAD = UTF8(`dateKey`) |
| Tema / dil | 6 tema (2 premium) / 6 dil (tr, en, de, ja, ko, zh) |

## Legacy migrasyon (v120 → Flutter)

İlk açılışta `LegacyMigrationScreen`, eski Capacitor uygulamasının
`http://localhost` origin'indeki `MemoriaJournalDB` v2 verisini tek seferlik
okur ve mevcut `LegacyMigrationService` üzerinden SQLite `days` tablosuna
aktarır. `web` günleri JS `browser_key` ile, `android` günleri eski Keystore
alias'ı `memoria_journal_v2` ile çözülür; XOR günleri ve PIN hash'i de taşınır.
Eski veri silinmez. Erişim hatasında bayrak yazılmaz; kullanıcıya JSON yedeği
içe aktarma yolu sunulur.

> Gerçek v120 cihazında internal testing ile doğrulanmadan Play'e yayınlama.

## Geliştirme ortamı

Flutter 3.24.5 / Dart 3.5.4. Android derlemesi **JDK 17** gerektirir
(sistemde yalnızca JDK 25 varsa Gradle 8.3 `Unsupported class file major
version 69` hatası verir):

```powershell
flutter config --jdk-dir="C:\Users\benhi\AppData\Local\Temp\opencode\jdk17\jdk-17.0.21+9"
$env:JAVA_HOME = "C:\Users\benhi\AppData\Local\Temp\opencode\jdk17\jdk-17.0.21+9"
flutter build apk --release
```

> Geçici JDK yolu kalıcı bir JDK 17 kurulumuyla değiştirilmelidir (bkz.
> `RELEASE_CHECKLIST.md`).

## Doğrulama

```powershell
flutter analyze
flutter test                      # 304 test
flutter test test/golden          # 6 tema + kart + composer + çöküş ekranı
```

Golden PNG'ler Flutter 3.24.5 / Windows ortamında üretilmiştir. Farklı
platformda `flutter test --update-goldens test/golden` ile yenileyin.

## Yayın

Bkz. [`RELEASE_CHECKLIST.md`](RELEASE_CHECKLIST.md).
