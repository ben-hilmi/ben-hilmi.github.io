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
| Tema / dil | 6 tema (2 premium) / 7 dil (tr, en, de, ja, ko, zh, pt) |

## Legacy migrasyon (v120 → Flutter)

İlk açılışta HTTPS ve HTTP localhost kaynakları okunur; notlar, PIN,
tercihler, ödül süreleri ve satın alma önbelleği aktarılır. Kaynak depolar
silinmez; yarım aktarım şifreli commit günlüğüyle devam eder. Geçiş hatasında
uygulama boş defterle açılmaz. Ayrıntılar docs/PARITY_CONTRACT.md §12'dedir.

## Geliştirme ortamı — yeni kaynak gereksinimi

Yerel ve CI sürümü Flutter 3.50.1 / Dart 3.14.0 / JDK 17.
AGP 9.3.1, Gradle 9.5.0, Kotlin 2.4.20, compile/target API36, min API24.
in_app_purchase 3.3.1 + Android uygulaması 0.5.0+2, Billing 8.0.0 kullanır.
Android sürümü pubspec.yaml içindeki 12.1.0+121 değerinden gelir.

Bağımlılıklar yeni SDK ile çözüldü ve pubspec.lock güncellendi. Android Studio
için yerel SDK yolu android/local.properties içindedir. Android hazırlığı
sırasında Windows eklenti symlink adımını atlamak için PowerShell oturumunda
`$env:FLUTTER_WINDOWS = 'false'` kullanılabilir. Windows masaüstü hedefi
Windows Geliştirici Modu gerektirir. Android derlemesi için Android API 36,
NDK 28.2.13676358 ve CMake 3.22.1 kullanılır.

## Doğrulama

```powershell
flutter analyze --no-fatal-infos
flutter test
flutter test test/golden          # 6 tema + kart + composer + çöküş ekranı
```

Golden PNG'ler Flutter 3.50.1 ile doğrulanan Flutter ekranlarını izler.
Cihazda görünüm veya font değişirse golden dosyalarını güncellemeden önce
v120 referansıyla karşılaştırın.

## Yayın

Bkz. [`RELEASE_CHECKLIST.md`](RELEASE_CHECKLIST.md).
