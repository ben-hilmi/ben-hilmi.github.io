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
flutter build appbundle --release --no-pub --dart-define=MEMORIA_AD_TEST=false
```

`--no-fatal-infos` yalnızca v120 görsel uyumluluğu için korunan eski renk
API'lerine yönelik bilgilendirmeler içindir. Hata ve uyarılar engelleyicidir.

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
- Varsayılan ve CI eşiği **%79**'dur. Son ölçüm %79,34'tür (9621/12126 satır);
  tam %80'e yuvarlayıp kırılgan hale getirmemek için bilinçli olarak %79 seçildi.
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

Yerel kontrol:

```bash
flutter test --coverage
dart run tools/check_coverage.dart coverage/lcov.info
```

## 3. Golden görüntü politikası

Golden testler `test/golden/` altındadır ve CI'da ayrı bir adımda çalıştırılır:

```bash
flutter test test/golden --reporter expanded
```

Golden görselleri kaynak koda eşlik eder; piksel farkı CI'da başarısız olur.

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
9. `test/golden/font_lock_test.dart`, iki golden fontunun SHA-256 değerini
   kilitler; font asset'i sessizce değiştirilemez.
10. `crash_screen` detay metninde host'a bağlı `monospace` fontu kullanılmaz;
    golden'da Ahem, üretimde tema fontu devralınır.

## 4. Yorumlar ve istisnalar

- CI'da upload key olmadığı için release AAB yalnızca derleme doğrulamasıdır;
  `allowDebugSigning=true` geçici olarak eklenir ve artifact yayına gönderilmez.
- Gerçek AdMob ID'leri release derlemesinde kullanılır; test ID'leri kapalıdır.
- Bu kapılar RELEASE_CHECKLIST.md içindeki manuel kontrollerin yerine geçmez.
