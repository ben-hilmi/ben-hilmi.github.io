# Faz 7 — Yayın Kontrol Listesi

> PRD v3.0 §18 / §20. Durum: **kısmî tamamlandı** — yerel yapılandırma ve
> derleme doğrulandı; Play Console / gerçek anahtar / cihaz adımları bekliyor.

## 1. Tamamlanan yerel doğrulama ✓

| Adım | Sonuç |
|---|---|
| `flutter analyze` | ✅ 0 issue (Flutter 3.24.5 / Dart 3.5.4) |
| `dart format --set-exit-if-changed lib test` | ✅ 160 dosya, 0 değişiklik |
| `flutter test` | ✅ 304/304 test geçti |
| Golden testler | 6 tema + kart (boş/dolu) + composer + çöküş ekranı |
| Performans korumaları | 500 günlük veride tembel liste, kaydırmada widget birikimi yok |
| `flutter build apk --release -PallowDebugSigning=true` | ✅ 48.4 MB APK üretildi (yalnızca yerel doğrulama) |
| `flutter build appbundle --release -PallowDebugSigning=true` | ✅ 28.1 MB AAB üretildi (yalnızca yerel doğrulama) |
| APK kimliği | `com.memoriacards.app`, versionCode `121`, minSdk 23, targetSdk 35 |
| İmza mekanizması | Release derlemesinde `key.properties` zorunlu; yoksa `GradleException` (debug fallback kaldırıldı) |
| Android/iOS config | PRD §4.4 ile uyumlu; Face ID + encryption anahtarları mevcut, `allowBackup=false`, iOS AdMob App ID eklendi |

### Derleme ortamı notu

Flutter 3.24.5'in Gradle 8.3'ü JDK 25 ile çalışmaz. Geçici JDK 17 şurada:

```
C:\Users\benhi\AppData\Local\Temp\opencode\jdk17\jdk-17.0.21+9
```

**Yapılacak:** JDK 17'yi kalıcı bir dizine kur (örn.
`C:\Program Files\Eclipse Adoptium\jdk-17`) ve Flutter config'i oraya yönlendir:

```powershell
flutter config --jdk-dir="C:\Program Files\Eclipse Adoptium\jdk-17"
```

Ayrıca `haptic_feedback` paketi kaldırıldı: uygulama Flutter'ın yerleşik
`HapticFeedback.selectionClick()` API'sini kullanıyor ve 0.6.x eklentisi
Flutter 3.24 ile uyumsuzdu (AGP 8.7.2 / Gradle 8.9 istiyor). `compileSdk`
36'ya çıkarıldı (`flutter_secure_storage 10.x` gereksinimi); `targetSdk`
PRD gereği 35'te kaldı.

## 2. İmza anahtarı — ZORUNLU ⚠️

Mevcut APK **debug sertifikasıyla** imzalı (`CN=Android Debug`). Play Store'a
yüklenemez ve v120 güncellemesi olarak kabul edilmez.

1. `android/key.properties.example` dosyasını `android/key.properties` olarak kopyala.
2. **v120 ile aynı upload key**'i kullan (yeni anahtar üretirsen Play Console
   "different certificates" hatası verir). Anahtar kayıpsa Play Console →
   *App integrity* → *Upload key reset* talebi gönder.
3. Gerçek değerleri gir: `storePassword`, `keyPassword`, `keyAlias`, `storeFile`.
4. `key.properties` ve `*.jks` / `*.keystore` dosyaları `.gitignore` içinde —
   **asla commit etme**.
5. Yeniden derle: `flutter build appbundle --release`.
6. **Yalnızca yerel debug doğrulaması** için anahtar olmadan derleme gerekiyorsa
   `flutter build apk --release -PallowDebugSigning=true` kullan; bu AAB/APK
   Play Store'a asla yüklenmez. Anahtar varken bu flag gerekmez.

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

Üretim derlemesi (upload key mevcutken; CI bu bayrağı açıkça geçirir):

```powershell
flutter build appbundle --release --dart-define=MEMORIA_AD_TEST=false
```

CI'da `android/key.properties` olmadığı için derleme kapısı ayrıca
`-PallowDebugSigning=true` kullanır; bu çıktı yalnızca derleme doğrulamasıdır,
Play Store'a yüklenmez.

**Kural:** UMP onayı alınmadan hiçbir reklam isteği gönderilmez; onay formunda
izin geri çekilirse önbellekteki reklamlar anında silinir. Safe Mode, migrasyon
ve PIN ekranlarında reklam gösterilmez.

### iOS release notu (macOS gerekli)

`ios/Podfile` depoda mevcuttur; iOS derlemesinden önce macOS üzerinde
`cd ios && pod install` çalıştırılmalıdır. Windows'ta CocoaPods çalışmaz.

## 4. Legacy migrasyon — KOD TAMAMLANDI, CİHAZ DOĞRULAMASI BEKLİYOR ⚠️

Uygulama ilk açılışta tek seferlik görünmez WebView köprüsüyle eski Capacitor
IndexedDB verisini okuyup mevcut `LegacyMigrationService` üzerinden SQLite'a
aktarıyor. `browser_key` JS içinde, android günleri Keystore alias
`memoria_journal_v2` ile native çözülüyor; XOR katmanı ve PIN hash'i de taşınıyor.
WebView oluşturulmadan önce yapılan native dizin kontrolü, erişim hatasında
"veri yok" bayrağı yazılmasını engelliyor.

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

`StoreIapRepository` yalnızca istemci tarafındaki SKU durumunu saklar/gerer.
Mağaza faturası kriptografik olarak doğrulanmaz ve yetki (entitlement) sunucu
tarafından sağlanmaz; jailbroken/root cihazlarda yerel durum değiştirilebilir.
**Gelir lansmanından önce** güvenli bir backend receipt-validation ve yetki
kaynağı eklenmelidir. Bu depoda doğrulama taklidi yapılmaz; mevcut davranış
yalnızca platformun `purchaseStream` durumuna dayanır.

## 6. Yayın sonrası

- [ ] Hata oranı (Crashlytics/Play Console) izleniyor
- [ ] UMP / reklam doluluk oranı izleniyor
- [ ] Kullanıcı yedek geri yükleme şikâyetleri takip ediliyor
