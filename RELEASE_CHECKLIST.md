# Memoria 12.1.0 (121) Android yayın kontrol listesi

## 1. Yerel doğrulama

| Kontrol | Sonuç |
|---|---|
| Araç zinciri | Flutter 3.50.1, Dart 3.14.0, AGP 9.3.1, Gradle 9.5.0, Kotlin 2.4.20, compileSdk/targetSdk 36, minSdk 24, NDK = Flutter varsayılanı. JDK sürümü yerel kabukta `java` bulunmadığından teyit edilemedi |
| Bağımlılıklar | `flutter pub get --enforce-lockfile` ile kilit dosyasından çözüldü. Google Play Billing 8.0.0 (bilinçli pin). `path_provider` doğrudan bağımlılıktan çıkarıldı; `file_picker` 13.4.1 |
| Statik analiz | `flutter analyze` → No issues found (0 hata, 0 uyarı, 0 bilgi) |
| Otomatik test | 334 test geçti. Birim, widget, golden ve büyük defter senaryoları dahil |
| Debug APK | Derlendi. Paket kimliği ile APK 16 KB ZIP hizalaması doğrulandı |
| Yerel release AAB | Derlendi. Android Debug sertifikası, AAB manifesti ve 9 yerel ELF dosyasının 16 KB LOAD hizalaması doğrulandı |
| Android paket kimliği | com.memoriacards.app, versionCode 121, versionName 12.1.0, minSdk 24, targetSdk 36 |
| Android Studio Run | Emülatör ADB'de çevrimdışı kaldı. Uygulamanın Android cihazdaki açılışı doğrulanamadı |

> **Doğrulama kapsamı notu:** APK/AAB derleme satırları önceki oturumun sonucudur. Bu oturumda yalnızca `flutter analyze`, `flutter test`, `dart format --set-exit-if-changed` ve `flutter pub get` çalıştırıldı; ikili dosya üretilmedi. JDK sürümü teyit edilmedi.

## 2. İmza anahtarı — ZORUNLU ⚠️

Yerel APK ve AAB **debug sertifikasıyla** imzalı (`CN=Android Debug`). Play Store'a
yüklenemez ve v120 güncellemesi olarak kabul edilmez.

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

## 4. Legacy migrasyon — KOD TAMAMLANDI, CİHAZ DOĞRULAMASI BEKLİYOR ⚠️

Uygulama ilk açılışta eski Capacitor HTTPS ve HTTP localhost depolarını okur. Şifreli SQLite hazırlık alanı yarım aktarımı sürdürür. Android Keystore anahtarı ve şifreli eski kayıtlar mevcut biçimleriyle desteklenir. PIN, tercihler ve satın alma önbelleği geçişe dahildir. Hatalı kayıtlar aktarım tamamlandı işaretini engeller. Kaynak depolar korunur.

- [ ] gerçek v120 cihazında WebView IndexedDB erişimi doğrulandı
- [ ] android provider günleri Keystore köprüsüyle çözüldü
- [ ] web provider günleri browser_key ile çözüldü
- [ ] internal testing: tüm notlar + PIN doğru görünüyor
- [ ] migrasyon başarısızsa bayrak yazılmıyor, JSON import öneriliyor

## 5. Internal testing → Üretim

- [ ] AAB yüklendi, Play Console ön kontrolü temiz
- [ ] UMP onay akışı (onay / red) ve **onay geri çekme** cihazda test edildi
- [ ] IAP soğuk açılışta önbellekten, kalıcı SKU yoksa restore ile geri geldi
- [ ] **Gelir lansmanı öncesi:** sunucu tarafı fatura doğrulaması / backend
      entitlement kaynağı tamamlandı (bkz. §5.1)
- [ ] Rewarded reklam → 7 gün premium erişim cihazda doğrulandı
- [ ] `theme_adacayi` / `theme_sakura` satın alma + geri yükleme doğrulandı
- [ ] Safe Mode sonrası not / PIN / satın alma / ödül birebir korundu
- [ ] 7 dilde çöküş ekranı ve temel akışlar kontrol edildi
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
