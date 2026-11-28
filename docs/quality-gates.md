# Kalite kapıları

Bu dosya `.github/workflows/quality-gates.yml` içindeki otomatik kontrollerin
nailiyet politikasını açıklar. CI kapıları yalnızca "çalışıyor mu?" sorusunu
değil, "güvenle değiştirilebilir mi?" sorusunu da yanıtlar.

## 1. Biçim, analiz ve derleme

Sırasıyla çalıştırılır:

```bash
flutter pub get --enforce-lockfile
dart format --set-exit-if-changed lib test tools
flutter analyze --no-fatal-infos
dart run tools/check_platform_support.dart
flutter build apk --debug --no-pub                       # yerel/Android native compile
flutter build appbundle --release --no-pub --dart-define=MEMORIA_AD_TEST=false
```

`--no-fatal-infos` yalnızca v120 görsel uyumluluğu için korunan eski renk
API'lerine yönelik bilgilendirmeler içindir. Hata ve uyarılar engelleyicidir.

`tools/check_platform_support.dart`, destek matrisi ile Windows eklenti
kayıtlarının tutarlılığını denetler; ayrıca Android `localeConfig`, splash
tema/API, iki bildirim kanalı, rationale/settings köprüleri, plan saat belirteçleri,
7 dil `strings.xml` belirteçlerini, `LocaleListCompat.create(Locale.forLanguageTag(...))`
çağrısını (yanlış `LocaleListCompat.forLanguageTag` yerel Kotlin derlemesini
kırmıştı) ve launcher ikonlarının (A7) şeffaf foreground /
farklı round dosyası invariantsını kontrol eder. Piksel düzeyindeki alfa denetimi
`test/unit/launcher_icons_test.dart` içinde, yeniden üretim ise idempotent
`tools/generate_launcher_icons.dart` ile yapılır. Bu statik kapı native derleme
yerine geçmez; cihaz doğrulaması `RELEASE_CHECKLIST.md` içinde manueldir.
Windows best-effort bir masaüstü hedefidir:
SQLite FFI ile çalışır, reklam/IAP/migrasyon pasiftir. Ayrı bir
`windows-smoke` job'u `windows-latest` üzerinde `flutter build windows`,
`ios-smoke` job'u `macos-latest` üzerinde `flutter build ios --no-codesign`
derlemelerini doğrular. iOS job'u imza yapmaz; yalnızca pod çözümü ve derleme
sağlığını gösterir (bkz. `docs/SUPPORTED_PLATFORMS.md`).

Android toolchain CI'da JDK 17, Flutter 3.50.1 ve AGP `9.3.2` ile pinlidir.
AGP `9.3.1`, `lintVitalAnalyzeRelease` sırasında `List.removeLast()`
`NoSuchMethodError` üretiyordu (Google Issue #522845800); `9.3.2` bu hatayı
düzeltir. Lint'i kapatmak yerine yama sürümüne yükseltildi.

## 2. Test ve coverage politikası

CI şu komutu çalıştırır:

```bash
flutter test --no-pub --coverage --concurrency=4 --reporter compact
dart run tools/check_coverage.dart coverage/lcov.info
```

- CI `ubuntu-24.04` ve Flutter `3.50.1` üzerinde pinlidir; testler `--no-pub`
  ve `--concurrency=4` ile çalışır.
- `coverage/lcov.info` derleme çıktısıdır; commit edilmez ve CI artifact olarak
  14 gün saklanır.
- Varsayılan ve CI eşiği **%79**'dur. Son ölçüm %81,55'dir (10956/13435 satır);
  tam %80'e yuvarlayıp kırılgan hale getirmemek için eşik bilinçli olarak %79'da tutulur.
- Eşik `tools/check_coverage.dart` içindeki `kDefaultMinimumCoverage` sabitinde
  tek kaynak olarak tutulur; CI ve yerel komut `--min` geçirmez.
- Eşik bir **ratchet** gibi davranır: kapsam arttığında eşik yükseltilir,
  azaldığında asla düşürülmez.
- Yeni özellik ve refactor'lar eşiği düşürmemelidir. Kapsam düşüşü, ya eksik
  test ya da ölü kod işaretidir.
- `tools/check_coverage.dart` harici paket kullanmaz; `LF`/`LH` kayıtlarını
  toplayıp global satır kapsamını doğrular.
- Eşik ihlali `exit 1` döndürür; eksik dosya ve okunamayan ölçüm ayrı hata
  kodlarıyla ayırt edilir.
- `test/unit/app_type_test.dart` 7 kademeli tipografi ölçeğini, tema metin
  stillerini ve `lib` içinde 8/9px veya kesirli `fontSize` literal'ı kalmadığını
  korur.
- `test/unit/design_tokens_test.dart` boşluk/radius/elevation/motion ailelerinin
  tek kaynak ve eski `MemoriaGeometry` sabitlerinin alias olduğunu korur.
- `test/unit/ui_icon_gate_test.dart` arayüz koduna emoji, dil bayrağı, `✦`,
  elle çizilen `FeatherIcon` veya silinen özel ikon fontunun dönüşünü engeller;
  UI glyph'leri tek Material ikon ailesinden gelmelidir.
- `test/unit/launcher_icons_test.dart` A7 launcher varlıklarının şeffaf
  foreground ve gerçek daire round dosyası invariantsını piksel düzeyinde
  doğrular.
- `test/unit/i18n_parity_test.dart` 7 dil kataloğundaki 231 `AppStrings` anahtarını
  ve `BackupStrings` / `LockStrings` / `V120Copy` sayılarını senkron tutar; A18,
  A23 ve A24 metinleri bu kapıdan geçer.
- `test/unit/ad_native_style_test.dart` A25 için native reklam `customOptions`
  içinde 7 dilde sponsor/kapat metinlerini ve 11sp rozet boyutlarını doğrular.
- `test/unit/ad_repository_impl_test.dart` A23 için `tagForUnderAgeOfConsent`
  varsayılanını (`false`) ve `--dart-define=MEMORIA_UNDER_AGE=true` enjeksiyonunu
  doğrular.
- `test/widget/legacy_migration_screen_test.dart` A18 kurtarma yardımı
  dialog'unun uygulama içi akışta açıldığını, uydurma bağlantı üretmediğini
  doğrular. A13'ün `kDebugMode` kapısı mevcut çöküş testleri ve goldens ile
  korunur.

Yerel kontrol:

```bash
flutter test --coverage
dart run tools/check_coverage.dart coverage/lcov.info
```

## 3. Kontrast kapısı

Altı temanın okuma yüzeyleri ayrı bir CI adımında doğrulanır:

```bash
flutter test --no-pub test/unit/theme_contrast_test.dart test/unit/theme_tokens_test.dart
```

- `theme_contrast_test.dart` 6 tema × 8 metin/yüzey çifti için AA (4.5:1)
  eşiğini zorunlu kılar.
- `theme_tokens_test.dart` tema kimliklerini, koyu/açık sınıflandırmayı ve
  yüzey token tutarlılığını korur.
- Renk paleti değişiklikleri bu kapıdan geçmek zorundadır; eşik düşürülmez.

## 4. Golden görüntü politikası

Golden testler `test/golden/` altındadır ve CI'da ayrı bir adımda çalıştırılır:

```bash
flutter test test/golden --reporter expanded
```

Golden görselleri kaynak koda eşlik eder; piksel farkı CI'da başarısız olur.

İki kapsam vardır:

- **Bileşen goldens** (`ui_golden_test.dart`, `theme_golden_test.dart`):
  gün kartı, composer, çöküş ekranı ve 6 tema gösterimi.
- **Tam ekran akış goldens** (`flow_golden_test.dart`): 6 tema × 4 kritik
  ekran — günlük akışı (gerçek üst navigasyon + kart + composer), kilit ekranı,
  ayarlar sayfası (gerçek `SettingsPage` + provider'lar) ve çöküş ekranı.
  Yıl rozeti `DateTime.now().year` üzerinden kurulur; takvim ilerledikçe
  golden bozulmaz.

### Determinism

`test/golden/golden_helpers.dart` şunları sabitler:

- `Ahem` fontu: platformlar arası aynı glyph çıktısı.
- `TextScaler.noScaling`: cihaz yazı boyutu ayarından bağımsızlık.
- `disableAnimations: true`: zamanlamaya bağlı farkların önlenmesi.
- `Size(400, 780)` ve `devicePixelRatio = 1`: sabit piksel tuvali.
- Flutter SDK sürümü CI'da `3.50.1` olarak sabittir.

### Güncelleme kuralları

1. Golden'lar yalnızca kasıtlı UI değişikliklerinde güncellenir.
2. Güncelleme yerel olarak yapılır:

   ```bash
   flutter test --update-goldens test/golden
   ```

3. Üretilen PNG diff'i gözden geçirilir; beklenmeyen değişiklik commit edilmez.
4. Bir PR'da yalnızca ilgili golden'lar güncellenir.
5. Flutter SDK yükseltmesi piksel farkı yaratıyorsa, golden yenilemesi aynı
   toolchain değişikliği PR'ında yapılır ve gerekçe commit mesajına yazılır.
6. Golden güncellemesi "testi geçirmek için" yapılmaz; davranış değişikliği
   önce widget testiyle ifade edilmelidir.
7. Golden PNG içeren PR'lerde `golden-update` etiketi zorunludur; CI bu etiketi
   kontrol eder.
8. Golden başarısızlıklarında üretilen `*_masterImage`/`*_testImage`/
   `*Diff` PNG'leri CI artifact olarak yüklenir.
9. `test/golden/font_lock_test.dart`, Outfit fontunun SHA-256 değerini kilitler
   ve silinen özel ikon fontunun geri gelmemesini denetler; font asset'i sessizce
   değiştirilemez.
10. `crash_screen` detay metninde host'a bağlı `monospace` fontu kullanılmaz;
    golden'da Ahem, üretimde tema fontu devralınır.
11. A26 sistem çubuğu renkleri `ThemeTokens.systemUiOverlayStyle` üzerinden
    `AnnotatedRegion` ile uygulanır; kabuk değişiklikleri golden ve widget
    testleriyle korunur. Bu oturumda golden PNG'leri değişmedi; PR'da
    `golden-update` etiketi yalnızca önceki fazdaki golden diff'i için gereklidir.

## 5. Yorumlar ve istisnalar

- CI'da upload key olmadığı için release AAB yalnızca derleme doğrulamasıdır;
  `allowDebugSigning=true` geçici olarak eklenir ve artifact yayına gönderilmez.
- Gerçek AdMob ID'leri release derlemesinde kullanılır; test ID'leri kapalıdır.
- Bu kapılar RELEASE_CHECKLIST.md içindeki manuel kontrollerin yerine geçmez.
