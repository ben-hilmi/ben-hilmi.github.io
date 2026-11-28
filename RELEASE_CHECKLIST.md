# Memoria 12.1.0 (121) Android yayın kontrol listesi

## 1. Yerel doğrulama

| Kontrol | Sonuç |
|---|---|
| Araç zinciri | Flutter 3.50.1, Dart 3.14.0, AGP 9.3.2, Gradle 9.5.0, Kotlin 2.4.20, compileSdk/targetSdk 36, minSdk 24, NDK = Flutter varsayılanı. `flutter doctor -v` Android SDK 36.1 + Temurin JDK 17 (`flutter config --jdk-dir` üzerinden) doğruladı |
| Bağımlılıklar | `flutter pub get --enforce-lockfile` ile kilit dosyasından çözüldü. Google Play Billing 8.0.0 (bilinçli pin). `path_provider` doğrudan bağımlılıktan çıkarıldı; `file_picker` 13.4.1 |
| Statik analiz | `flutter analyze` → No issues found (0 hata, 0 uyarı, 0 bilgi) |
| Otomatik test | 533 test geçti. Birim, widget, golden (8 test), kontrast ve büyük defter senaryoları dahil |
| Kapsam | `flutter test --no-pub --coverage` → %81,46 (10911/13395 satır); kapı eşiği %79 (bkz. `docs/quality-gates.md`) |
| Platform destek kapısı | `dart run tools/check_platform_support.dart` geçti; Windows best-effort (SQLite FFI, reklam/IAP/migrasyon pasif), Android splash/locale/rationale/iki kanal belirteçleri de statik olarak denetleniyor, CI `windows-latest` compile smoke eklendi |
| Windows bağımlılıklarının Android etkisi | `hooks.user_defines.sqlite3.source` ile SQLite yalnızca Windows'a paketlenir; Android debug APK'da `libsqlite3.so` yok, Android derlemesi başarılı |
| Debug APK | `flutter build apk --debug --no-pub` yeniden derlendi ve geçti; bu derleme `MemoriaServices.kt` içindeki geçersiz `LocaleListCompat.forLanguageTag` çağrısını ortaya çıkardı, `LocaleListCompat.create(Locale.forLanguageTag(...))` ile düzeltildi ve statik kapıya eklendi. A25 çalışması sırasında `android.R.attr.colorSurface` platform attr olmadığı için `colorBackground` kullanıldı; Kotlin/7 dil `strings.xml` doğrulandı |
| Yerel release AAB | Derlendi. Android Debug sertifikası, AAB manifesti ve 9 yerel ELF dosyasının 16 KB LOAD hizalaması doğrulandı |
| Android paket kimliği | com.memoriacards.app, versionCode 121, versionName 12.1.0, minSdk 24, targetSdk 36 |
| Android Studio Run | Emülatör ADB'de çevrimdışı kaldı. Uygulamanın Android cihazdaki açılışı doğrulanamadı |

> **Doğrulama kapsamı notu:** Bu oturumda Android debug APK yerel olarak derlenip native Kotlin/Dart kodu doğrulandı (JDK 17, SDK 36.1); Android cihaz/emülatör bağlı olmadığı için splash/izin/hatırlatıcı saati, A20 sheet, A23 UMP öncesi açıklama ve A25 native reklam görsel akışları cihazda çalıştırılamadı. `flutter analyze`, `flutter test --coverage`, kapsam kapısı, platform destek kapısı, kontrast kapısı, golden suite ve `dart format` çalıştırıldı; golden PNG'leri değişmedi. iOS signing/bundle ve App Store Connect ile API 31+ görsel/izin akışları macOS/Xcode veya gerçek cihaz gerektirir; yalnızca statik kapı ve unsigned iOS compile smoke (CI) ile korunur.

## 2. İmza anahtarı — ZORUNLU ⚠️

Yerel APK ve AAB **debug sertifikasıyla** imzalı (`CN=Android Debug`). Play Store'a
yüklenemez ve v120 güncellemesi olarak kabul edilmez.

> **Bu depoda `android/key.properties` mevcut olsa da `keyAlias=CHANGE_ME` ve
> `storeFile` tanımsızdır.** Yani gerçek upload key henüz yapılandırılmamıştır;
> AAB üretim imzası **_blocked_** durumundadır. Aşağıdaki adımlar tamamlanmadan
> yayın söz konusu değildir.

1. `android/key.properties.example` dosyasını `android/key.properties` olarak kopyala.
2. **v120 ile aynı upload key**'i kullan (yeni anahtar üretirsen Play Console
   "different certificates" hatası verir). Anahtar kayıpsa Play Console →
   *App integrity* → *Upload key reset* talebi gönder.
3. Gerçek değerleri gir: `storePassword`, `keyPassword`, `keyAlias`, `storeFile`.
4. `key.properties` ve `*.jks` / `*.keystore` dosyaları `.gitignore` içinde —
   **asla commit etme**.
5. Yeniden derle: `flutter build appbundle --release`.
6. SDK yolları `android/local.properties` içinde hazırsa yerel AAB doğrulaması için Android dizininde `.\gradlew.bat :app:bundleRelease -PallowDebugSigning=true '-Ptarget-platform=android-arm,android-arm64,android-x64'` çalıştırılabilir. Bu seçenek debug sertifikasıyla yerel derlemeye izin verir.

## 3. Play Console / External servis kimlikleri — ZORUNLU ⚠️

| Öğe | Yer | Durum |
|---|---|---|
| AdMob App ID | Android manifest + iOS `Info.plist` | Doğrula |
| Interstitial ad unit ID | `AdConstants.interstitialId` (`.../8612431220`) | Yayınlanan AAB'den doğrulandı |
| Native ad unit ID | `AdConstants.homeNativeId` / `feedNativeId` | Yayınlanan AAB'den doğrulandı |
| Rewarded ad unit ID | `AdConstants.rewardedId` (`.../5714813254`) | Yayınlanan AAB'den doğrulandı (placeholder değil) |
| IAP SKU `theme_adacayi` (sage/forest) | Play Console | Doğrula |
| IAP SKU `theme_sakura` (blossom) | Play Console | Doğrula |
| UMP consent | Play Console → Privacy & messaging | Doğrula |

Reklam ID'leri yayınlanan v120 AAB'sinden doğrulandı. `AdConstants.useTestIds`
varsayılan olarak **`false`**'tur: yani normal derlemede üretim ID'leri kullanılır.
Test ID'leri yalnızca geliştirme derlemesinde açılır:

```powershell
flutter build apk --debug --dart-define=MEMORIA_AD_TEST=true
```

Üretim derlemesi (Play Console sisteminde kayıtlı upload key ile):

```powershell
flutter build appbundle --release --dart-define=MEMORIA_AD_TEST=false
```

CI, yerel derleme doğrulaması için android/gradle.properties dosyasına geçici olarak allowDebugSigning=true yazar.

**Kural:** UMP onayı alınmadan hiçbir reklam isteği gönderilmez; onay formunda
izin geri çekilirse önbellekteki reklamlar anında silinir. Safe Mode, migrasyon
ve PIN ekranlarında reklam gösterilmez.

### iOS release notu (macOS gerekli)

`ios/Podfile` depoda mevcuttur; iOS derlemesinden önce macOS üzerinde
`cd ios && pod install` çalıştırılmalıdır. Windows'ta CocoaPods çalışmaz.

- [ ] Dağıtım hedefi Podfile ve Xcode'da 13.0 (CI bekçisi bunu denetler)
- [ ] `Info.plist`: AdMob App ID, Face ID, ATT ve galeri izinleri mevcut (CI bekçisi)
- [ ] Bundle ID `com.memoriacards.memoriaFlutter` App Store Connect ile aynı
- [ ] Apple Developer Team + provisioning profile Xcode'da seçili
- [ ] `flutter build ios --release` macOS'ta başarılı; TestFlight yüklendi
- [ ] StoreKit ürün ID'leri (`theme_adacayi`, `theme_sakura`) App Store Connect'te tanımlı
- [ ] AdMob iOS App ID / reklam birimleri üretim değerleriyle doğrulandı
- [ ] iOS'ta legacy migrasyon kapalı; yedek içe aktarma yolu TestFlight'ta denendi

## 4. Legacy migrasyon — KOD TAMAMLANDI, CİHAZ DOĞRULAMASI BEKLİYOR ⚠️

Uygulama ilk açılışta eski Capacitor HTTPS ve HTTP localhost depolarını okur. Şifreli SQLite hazırlık alanı yarım aktarımı sürdürür. Android Keystore anahtarı ve şifreli eski kayıtlar mevcut biçimleriyle desteklenir. PIN, tercihler ve satın alma önbelleği geçişe dahildir. Hatalı kayıtlar aktarım tamamlandı işaretini engeller. Kaynak depolar korunur.

- [ ] gerçek v120 cihazında WebView IndexedDB erişimi doğrulandı
- [ ] android provider günleri Keystore köprüsüyle çözüldü
- [ ] web provider günleri browser_key ile çözüldü
- [ ] internal testing: tüm notlar + PIN doğru görünüyor
- [ ] migrasyon başarısızsa bayrak yazılmıyor, JSON import öneriliyor
- [ ] başarısız ekranda ham tanılama kodu görünmüyor; "Detayları kopyala" çalışıyor
- [ ] başarısız ekrandaki "Kurtarma yardımı" uygulama içi dialog'u açılıyor; yönlendirme mevcut yedekten geri yükleme akışına gidiyor (A18)
- [ ] "Uygulamaya geç ve yedeği içe aktar" ile deftere giriliyor; sonraki açılışta migrasyon yeniden deneniyor
- [ ] PIN hash'i SharedPreferences'da değil Android Keystore / iOS Keychain'de; eski düz kopya siliniyor
- [ ] HTTPS/HTTP PIN çakışması aktarımı durdurmuyor; kullanıcı seçimi soruluyor ve seçilen PIN güvenli depoda kalıcı oluyor
- [ ] Aktarımda 2 kaynak ilerlemesi ve geçen süre görünüyor; İptal/geri onayı kaynak veriyi koruyor
- [ ] İlk migrasyon ekranı cihaz/kayıtlı dilde açılıyor; kayıtlı tercih sistem dilini override ediyor

## 5. Internal testing → Üretim

- [ ] AAB yüklendi, Play Console ön kontrolü temiz
- [ ] UMP onay akışı (onay / red) ve **onay geri çekme** cihazda test edildi
- [ ] UMP formundan önce tek seferlik uygulama içi açıklama görünüyor; ikinci açılışta tekrar gelmiyor ve karar yine UMP'de kalıyor (A23)
- [ ] `--dart-define=MEMORIA_UNDER_AGE=true` ile yapılan özel derlemede UMP under-age bayrağı doğrulandı; varsayılan derlemede `false` (A23)
- [ ] IAP soğuk açılışta önbellekten, kalıcı SKU yoksa restore ile geri geldi
- [ ] **Gelir lansmanı öncesi:** sunucu tarafı fatura doğrulaması / backend
      entitlement kaynağı tamamlandı (bkz. §5.1)
- [ ] Rewarded reklam → 7 gün premium erişim cihazda doğrulandı
- [ ] `theme_adacayi` / `theme_sakura` satın alma + geri yükleme doğrulandı
- [ ] PIN kaldırma, PIN değiştirme ve kilidi kapatma akışları mevcut PIN doğrulaması istiyor
- [ ] Windows'ta geniş pencerede (≥1440 px) takvim + kart + anı paneli yan yana; dar pencerede tek panel
- [ ] Üst çubuk düğmeleri mevcut ayarlar/takvim/arama/özet akışlarını açıyor; Focus Mode yan panelleri kapatıp tercihi koruyor
- [ ] Şifreli yedek açma sırasında ana isolate bloklanmıyor (PBKDF2 arka planda)
- [ ] Safe Mode sonrası not / PIN / satın alma / ödül birebir korundu
- [ ] 7 dilde çöküş ekranı ve temel akışlar kontrol edildi; üretim derlemesinde ham hata/stack görünmüyor (A13)
- [ ] Android 31+ splash geçişi ve koyu startup zemininde beyaz flaş olmadığı cihazda doğrulandı
- [ ] Android'de modal akışlar bottom sheet, iOS'te Cupertino sheet olarak açılıyor; geniş pencere/web'de mevcut üst hizalı dialog korunuyor ve uzun içerik (takvim) kaydırılabiliyor (A20)
- [ ] Durum çubuğu / navigasyon çubuğu renkleri 6 temada `ThemeTokens.systemUiOverlayStyle` ile tutarlı; geçişlerde beyaz flaş yok (A26)
- [ ] Native reklam rozetleri 7 dilde doğru metinle, hem açık hem koyu temada okunur renkte ve 11sp boyutunda görünüyor (A25)
- [ ] Onboarding'de çevrimdışı/şifreli ve yedekleme iddiaları dürüst ifadelerle gösteriliyor (A24)
- [ ] Launcher ikonu kare/yuvarlak maskelerde doğru kırpılıyor; foreground'daki opak kare görünmüyor (A7)
- [ ] Bildirim izni gerekçesi, "İzin ver" ve kalıcı ret durumunda "Ayarlarda aç" connector'ı cihazda doğrulandı
- [ ] Uygulama içi dil değişimi launcher adını ve bildirim kanal metinlerini de güncelledi
- [ ] Günlük hatırlatıcı ve "Bu gün" bildirimleri ayrı kanallarda görünüyor
- [ ] Ayarlardan seçilen günlük/geçmiş saatlerinde alarm kuruluyor; uygulama yeniden açıldığında ve cihaz yeniden başlatıldığında aynı saatte geliyor
- [ ] Fiziksel cihazda DevTools Timeline ile ≥60 FPS, jank <%1 ölçüldü
- [ ] v120 → Flutter güncellemesi (aynı paket adı + aynı imza) başarılı

### 5.1 Bilinen güvenlik sınırı — H10 ⚠️

`StoreIapRepository` yalnızca istemci tarafındaki SKU durumunu saklar.
Mağaza faturası kriptografik olarak doğrulanmaz ve yetki (entitlement) sunucu
tarafından sağlanmaz; jailbroken/root cihazlarda yerel durum değiştirilebilir.
**Gelir lansmanından önce** güvenli bir backend receipt-validation ve yetki
kaynağı eklenmelidir. Bu depoda doğrulama taklidi yapılmaz; mevcut davranış
yalnızca platformun `purchaseStream` durumuna dayanır.

## 6. Yayın sonrası

- [ ] Hata oranı (Crashlytics/Play Console) izleniyor
- [ ] UMP / reklam doluluk oranı izleniyor
- [ ] Kullanıcı yedek geri yükleme şikâyetleri takip ediliyor
