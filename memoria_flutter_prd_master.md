# MEMORIA CARDS — FLUTTER YENİDEN YAZIM
## Master Ürün & Mimari Şartnamesi — PRD v3.0 (v120 Doğrulanmış)

| Alan | Değer |
|---|---|
| **Doküman ID** | `PRD-MEMORIA-FLUTTER-003` |
| **Versiyon** | **3.0** — gerçek v120 kaynağı ve APK artifact'leriyle doğrulandı |
| **Tarih** | 18.11.2026 |
| **Durum** | Uygulama onaylandı — Faz 0/1 başladı |
| **Hedef** | React 19 + Capacitor 8 + Vite 8 (v120) → Flutter 3.24 / Dart 3.5 |
| **Kapsam** | Android + iOS öncelikli; Windows/macOS/web ikincil |
| **Kritik fark** | v2'deki yanlış varsayımlar (600.000 PBKDF2, şifreli yedek, sage/blossom) **tamamen kaldırıldı** |

> **Düzeltme (18.11.2026 AAB doğrulaması):** Bu belgedeki `pistachio` / `rose`
> tema kimlikleri ve `theme_pistachio` / `theme_rose` SKU'ları **yanlıştır**.
> Yayınlanan AAB'nin `index-C9dYWbyD.js` çıktısında gerçek kimlikler
> **`sage` / `blossom`**, gerçek SKU'lar **`theme_adacayi` / `theme_sakura`**,
> ödül anahtarları `memoria_sage_reward_until_v1` /
> `memoria_blossom_reward_until_v1`'dir. Renk token'ları için
> `docs/shipping_design_spec.md` dosyasına bakın. AAB her zaman otoritedir.

---

## 0. KAYNAK DOĞRULAMA RAPORU

Bu şartname, tahminlerle değil aşağıdaki **gerçek artifact'lerin doğrudan incelenmesiyle** hazırlanmıştır:

### 0.1 Doğrulanan dosyalar (salt okunur)

| Artifact | Konum | Doğrulanan bilgi |
|---|---|---|
| v120 APK | `Desktop\120 sürüm son 18.11.2026 yüklendi\app-release.apk` | Capacitor config, eklenti listesi, dex içerikleri |
| v120 AAB | aynı klasör\app-release.aab | Yayın artifact'i |
| React kaynak | `Desktop\memoria card\src` | 6 tema, veri modeli, şifreleme, yedek, PIN, kaydırma |
| React manifest | `Desktop\memoria card\package.json` | React 19.2, Vite 8, Capacitor 8.4, sürüm 1.0.71 |
| Flutter hedef | `Desktop\memoria_flutter` | Flutter 3.24.5 / Dart 3.5.4, counter şablonu, 7 hazır paket |

> **Not:** APK içindeki web bundle hash'i (`index-KzzjYhxE.js`) ile masaüstündeki `dist` bundle hash'i (`index-frbmyQDp.js`) farklıdır. Yani kaynak, v120'nin derlendiği commit ile birebir aynı olmayabilir. Yine de erişilebilir tek gerçek kaynak budur; şartname bu kaynağı referans alır, kritik sabitler APK üzerinden de teyit edilmiştir.

### 0.2 APK içinden doğrulananlar

```
capacitor.config.json  → appId: com.memoriacards.app
                         appName: Memoria Card
                         webDir: dist
                         backgroundColor: #121218

capacitor.plugins.json → @capacitor/app, filesystem, haptics,
                         local-notifications, share,
                         @memoria/capacitor-admob-nextgen
                         (com.getcapacitor.community.admob.AdMobNextGenPlugin)

classes.dex            → "SecureJournal", "AndroidKeyStore", "WebStorage" string'leri
bundle                 → "ffc850" (24), "268435456" (256 MB), "interstitial" (6)
bundle'da YOK          → "600000", "memoria-encrypted", "theme_adacayi"
```

**Sonuç:** Eski veri Android Keystore'da tutuluyor ve migrasyon teknik olarak mümkün (bkz. Bölüm 8). Reklam kodu özel Capacitor eklentisinde; JS tarafında kadans kuralı görünmüyor.

### 0.3 v2 → v3 düzeltilen kritik değerler

| Konu | v2 (yanlış) | v3 (doğru) |
|---|---|---|
| Android ID | `com.memoriacards.memoria_flutter` | `com.memoriacards.app` |
| PIN KDF | PBKDF2 600.000 | **PBKDF2 210.000** |
| Yedek | AES-GCM şifreli JSON | **Düz JSON, şifresiz** |
| Yedek limiti | 100 MB | **256 MB** |
| Veri AAD | `memoria-encrypted:v1:...` | **dateKey string'i** |
| Eski veri | — | **XOR + base64, anahtar `local_diary_user`** |
| Not modeli | `DayEntry` (tek gün) | **`dateKey → Entry[]` haritası** |
| Temalar | sage / blossom | **pistachio / rose** + 4 temel tema |
| Dil sayısı | 7 (pt dahil) | **6** (tr, en, de, ja, ko, zh) |
| Kaydırma | sadece yatay gün | **yatay ±gün + dikey ±yıl** |
| Reklam kadansı | v120'den doğrulandı sanıldı | **Yeni gereksinim** (v120'de yok) |

---

## 1. YÜRÜTME ÖZETİ

Memoria Cards; günleri kart destesi gibi gösteren, cam efektli, pastel temalı, **tamamen yerel** bir günlüktür. Flutter yeniden yazımının üç zorunlu sonucu vardır:

1. **Uyumluluk:** v120 yedekleri (düz JSON) ve eski cihaz verileri (Keystore + WebView) kaybedilmemelidir.
2. **Davranış sadakati:** 6 tema, 6 dil, yatay gün / dikey yıl kaydırma, 55 px eşik birebir korunmalıdır.
3. **Yeni gelir modeli:** 3-5 kadans + ödüllü 7 günlük premium temalar (pistachio/rose) Flutter'da **yeni özellik** olarak eklenir (kullanıcı onayı: 18.11.2026).

> **Uygulama sürümü ≠ doküman sürümü.** Eski uygulama v120'dir; bu dokümanın v3 olması Flutter projesinin sürümü değildir.

---

## 2. MEVCUT DURUM

### 2.1 Flutter çalışma alanı (denetim)

| Dosya | Durum | Aksiyon |
|---|---|---|
| `lib/main.dart` | Counter şablonu | Faz 0'da sıfırlanır |
| `test/widget_test.dart` | Counter testi | Faz 0'da sıfırlanır |
| `pubspec.yaml` | 7 paket hazır | Eksikler eklenir (Bölüm 4) |
| `android/app/build.gradle` | `applicationId = com.memoriacards.memoria_flutter`, minSdk belirsiz | **Faz 0'da düzeltilir** |
| `AndroidManifest.xml` | İzin yok, AdMob meta yok | **Faz 0'da düzeltilir** |
| `ios/Runner/Info.plist` | Face ID izni yok | **Faz 0'da düzeltilir** |

### 2.2 Eski projeye dokunulmayacak

`Desktop\memoria card`, `AndroidStudioProjects\memoriacardjournalnotes`, v120 APK/AAB dosyaları **referans amaçlıdır; hiçbir zaman değiştirilmez, silinmez, taşınmaz.** Tüm yazma işlemleri yalnızca `Desktop\memoria_flutter` içinde yapılır.

---

## 3. VİZYON VE İLKELER

| İlke | Kriter |
|---|---|
| Local-first | Uçak modunda tüm akışlar çalışır |
| Veri sürekliliği | v120 yedeği ve cihaz verisi Flutter'a aktarılır |
| Görsel sadakat | 6 tema token'ı birebir; ≥60 FPS |
| Gelir dengesi | 3-5 kadans, yazarken reklam yok, günlük üst sınır |
| Kırılganlığa dayanıklı | Safe Mode yalnızca UI tercihlerini sıfırlar |

---

## 4. TEKNOLOJİ YIĞINI

### 4.1 Mevcut paketler (pubspec.yaml — doğrulandı)

`flutter_bloc ^9.1.1`, `google_mobile_ads ^5.3.1`, `local_auth ^2.3.0`, `flutter_secure_storage ^10.3.4`, `cryptography ^2.9.0`, `easy_localization ^3.0.8`, `path_provider ^2.1.5`

### 4.2 Eklenecek paketler (Faz 0)

| Paket | Amaç |
|---|---|
| `sqflite` + `path` | Yerel SQLite (codegen gerektirmez; drift yerine tercih edildi — bkz. 4.3) |
| `in_app_purchase` | Premium tema SKU'ları |
| `pdf` + `printing` | PDF dışa aktarma |
| `uuid` | Entry id üretimi |
| `image_picker` | Fotoğraf (data URI uyumu) |
| `file_picker` | SAF ile yedek seçimi |
| `shared_preferences` | Tercihler, kadans sayaçları |
| `intl` | Tarih biçimlendirme |
| `flutter_localizations` | Material çevirileri |
| `haptic_feedback` | Kart "çıt" geri bildirimi |
| `crypto` | SHA-256 (bütünlük) |
| `device_info_plus`, `package_info_plus` | Hata raporu |
| `build_runner` + `json_serializable` (opsiyonel) | Model codegen — ilk fazda manuel JSON |

### 4.3 Neden drift değil sqflite?

Dart 3.5.4 / Flutter 3.24.5 ortamında drift'in kod üretimi (`build_runner`) ek kurulum ve ağ bağımlılığı getiriyor. İlk fazda **derlenebilirlik ve doğrulanabilirlik** önceliklidir. Repository soyutlaması korunduğu için ileride drift'e geçiş tek dosyayı etkiler. Bu karar PRD'ye işlenmiştir.

### 4.4 Android/iOS yapılandırması (Faz 0)

```gradle
// android/app/build.gradle
namespace = "com.memoriacards.app"
applicationId = "com.memoriacards.app"
minSdk = 23
targetSdk = 35
versionCode = 121        // v120'den sonra ilk Flutter sürümü
versionName = "12.1.0"
```

> VersionCode **mevcut Play Store versionCode'undan büyük** olmalıdır; 121 örnek değerdir, yayın öncesi Play Console'dan doğrulanır.

Manifest: `INTERNET`, `USE_BIOMETRIC`, `AD_ID`, AdMob APPLICATION_ID meta-data, `android:allowBackup="true"` (migrasyon için veri korunur).
iOS: `NSFaceIDUsageDescription`, `ITSAppUsesNonExemptEncryption = NO`.

---

## 5. VERİ MODELİ (v120 GERÇEĞİ)

### 5.1 Yapı

```dart
/// Tüm günlük verisi dateKey → entry listesi haritasıdır.
typedef JournalEntries = Map<String, List<JournalEntry>>;

class JournalEntry {
  final String id;        // string | number (v120'de her ikisi de olabilir)
  final String time;      // ZORUNLU, "HH:mm" (regex: ^([01]\d|2[0-3]):[0-5]\d$)
  final String text;      // ZORUNLU
  final String? image;    // data:image/(jpeg|png|webp|gif);base64,...
  final String? mood;     // opsiyonel emoji/mood
  final String? color;    // yellow | red | blue | green | purple
  final bool? favorite;
  final List<String>? tags; // en fazla 20 etiket, her biri en fazla 40 karakter
}
```

**Kurallar:**
- `dateKey` biçimi `YYYY-MM-DD` ve gerçek bir takvim günü olmalı (`backupFormat.js:1-5`).
- Entry içinde `dateKey`, `createdAt`, `updatedAt`, `photoUri` **yoktur** — v2 şartnamesindeki bu alanlar kaldırıldı.
- `id` hem string hem sayı olabilir; karşılaştırmalarda `String(id)` kullanılır.
- Silme işlemleri `extras.trash` içinde `{trashId, dateKey, entry, deletedAt}` olarak tutulur.
- Taslaklar `extras.drafts` içinde `dateKey → {text, image, editingEntry?}` olarak tutulur.

### 5.2 Yerel depolama şeması (v120)

| Katman | v120 | Flutter karşılığı |
|---|---|---|
| Veritabanı | IndexedDB `MemoriaJournalDB` v2 | SQLite `memoria.db` |
| Store'lar | `diary_entries_store`, `encrypted_days_v2`, `journal_metadata` | tablolar: `days`, `meta` |
| Gün kaydı | `{version:2, provider, iv, data}` | aynı alanlar + `dateKey` birincil anahtar |
| Metadata | `extras_v1`, `drafts_v1`, `migrated_v2` | `meta` tablosunda anahtar-değer |
| Eski veri | localStorage `diary_local_entries` | migrasyon sonrası silinmez (yedek) |

---

## 6. ŞİFRELEME VE GÜVENLİK (v120 GERÇEĞİ)

### 6.1 Günlük veri şifrelemesi

Her gün ayrı AES-256-GCM ile şifrelenir (`secureStorage.js:18-21`):

| Parametre | Değer |
|---|---|
| Algoritma | AES-256-GCM |
| IV | 12 bayt rastgele (`crypto.getRandomValues`) |
| **AAD** | `UTF8(dateKey)` — örn. `"2026-11-18"` |
| Çıktı | `{version: 2, provider, iv: base64, data: base64}` |
| Android | `SecureJournal` eklentisi → Android Keystore |
| Web | IndexedDB `browser_key` (non-extractable AES-GCM 256) |
| Windows | `memoriaWindows.protect()` (DPAPI) |

> **Kritik:** AAD bir sabit string değil, **o günün tarihidir**. Farklı tarihle çözümleme authentication hatası verir. v2'deki `memoria-encrypted:v1:...` sabiti tamamen kaldırıldı.

### 6.2 PIN güvenliği (`pinSecurity.js`)

```
PBKDF2-HMAC-SHA256
  iterations = 210000          ← 600.000 DEĞİL
  salt       = 16 bayt rastgele
  output     = 256 bit
  saklama    = "pbkdf2:<base64(salt)>:<base64(hash)>"
  anahtar    = localStorage["diary_pin_hash"]
  eski       = localStorage["diary_pin"] (düz metin, ilk başarılı açılışta değiştirilir)
  5 hatalı deneme → 30 saniye kilit (memoria_pin_retry_at)
```

### 6.3 Eski XOR katmanı (`cryptoUtils.js`)

v120'den daha eski kayıtlar XOR + base64 ile şifrelidir:

```dart
// decryptText(text, "local_diary_user")
// byte[i] = cipher[i] XOR key[i % key.length]  →  UTF-8 decode
```

Flutter, migrasyon sırasında hem XOR hem AES-GCM katmanını çözebilmelidir. XOR anahtarı sabit: **`local_diary_user`**.

### 6.4 Biyometri

`local_auth` ile cihaz kilidi; başarısızlıkta PIN ekranına düşer. Arka plan kilidi süreleri: Anında / 1 dk / 5 dk. `FLAG_SECURE` ile ekran görüntüsü engellenir.

---

## 7. YEDEK ALMA / GERİ YÜKLEME (v120 GERÇEĞİ)

### 7.1 Formatlar

```json
// Yeni (tercih edilen) — memoria-full v1
{
  "format": "memoria-full",
  "version": 1,
  "entries": { "2026-11-18": [ { "id": "...", "time": "14:30", "text": "..." } ] },
  "drafts": { "2026-11-19": { "text": "..." } },
  "trash": [ { "trashId": "...", "dateKey": "...", "entry": {...}, "deletedAt": "..." } ]
}

// Eski — memoria v2
{
  "format": "memoria",
  "version": 2,
  "exportedAt": "ISO-8601",
  "entries": { ... }
}
```

**Yedekler şifreli DEĞİLDİR.** Şifre isteyen kullanıcıya SAF üzerinden şifreli dosya seçeneği ayrı bir gelecek özelliktir; v120 uyumluluğu için düz JSON zorunludur.

### 7.2 Kurallar

| Kural | Değer |
|---|---|
| Maksimum boyut | **256 MB** (`268435456` byte — APK bundle'ında doğrulandı) |
| Doğrulama | `validateEntries`: tarih regex, time regex, text string, image data-URI regex, color ∈ 5 değer, tags ≤20/≤40 |
| Birleştirme | Aynı `id` + aynı içerik → duplicate; aynı `id` + farklı içerik → yeni UUID ile conflict |
| Taslak çakışması | Aktif taslak korunur, diğer sürüm `recoveredDraft: true` ile Trash'e konur |
| Güvenlik dosyası | Geri yüklemeden önce mevcut durum yazılır (v120 `writeRecovery`) |
| Bozuk fotoğraf | Atlanır, notlar kurtarılır, özet mesaj gösterilir |

---

## 8. LEGACY MIGRATION — ZORUNLU FAZ 1.5 ⚠️

### 8.1 Problem

Aynı `com.memoriacards.app` kimliğiyle güncelleme yayınlandığında Android veri dizinini korur; **ancak Flutter eski WebView/IndexedDB verisini okuyamaz.** Kullanıcı defteri boş görür → fiili veri kaybı.

### 8.2 Çözüm mimarisi

```
Flutter ilk açılış
   │
   ├─ SharedPreferences["memoria_migrated_v3"] == true → normal açılış
   │
    └─ false → LegacyMigrationScreen (tek seferlik, görünmez WebView)
         0. WebView OLUŞTURULMADAN ÖNCE Kotlin: eski app_webview/Default/IndexedDB
            dizini var mı? (yanlış "veri yok" tespitine karşı güvenlik kapısı)
         1. Görünmez WebView, http://localhost origin'inde MemoriaJournalDB v2'yi okur
         2. web provider → JS browser_key ile düz metin (key dışarı çıkmaz)
         3. android provider → Kotlin LegacyKeystoreChannel
            (alias memoria_journal_v2, AES-GCM, AAD=UTF8(dateKey), Base64 NO_WRAP)
         4. diary_entries_store → XOR("local_diary_user") Dart tarafında çözülür
         5. localStorage diary_pin_hash → LegacyPayload.pinHash
         6. LegacyWebPayloadConverter → backupJson → createDefaultMigrationRegistry()
            → LegacyMigrationService.run() → SQLite days + PIN + tek seferlik bayrak
         7. Hata/boş export AMA eski dizin varsa bayrak YAZILMAZ;
            kullanıcıya JSON yedeği içe aktarma yolu sunulur
         8. Başarıda "Notların aktarıldı ✓" gösterilir
```

### 8.3 Kurallar

- Migrasyon **yalnızca bir kez** çalışır; tekrar çalıştırılabilir ama idempotent olmalıdır.
- Başarısız olursa veri silinmez; kullanıcıya JSON yedeği içe aktarma yolu sunulur.
- Kullanıcıya "Eski uygulamayı kaldırmadan güncelleyin" uyarısı, ilk açılışta ve Store listemesinde gösterilir.
- Eski veri okunduktan sonra **silinmez** (geri dönüş için saklanır); sonraki sürümde temizlik değerlendirilir.
- Gerçek bir v120 cihazında **internal testing** zorunludur.

### 8.4 Yedek yol

Migrasyon köprüsü başarısız olursa:
1. Kullanıcı v120'den JSON yedek alır → Flutter `importBackup()` ile yükler.
2. `parseMemoriaBackup()` hem `memoria-full v1` hem `memoria v2` formatını kabul eder.

---

## 9. TEMA SİSTEMİ (v120 GERÇEĞİ + YENİ KARAR)

### 9.1 Gerçek 6 tema (`themes.js`)

| Kimlik | Zemin / base | Vurgu | Not |
|---|---|---|---|
| `light` | `#e8eaf6 → #fce4ec → #e0f7fa → #f3e5f5` gradyan | `#785ac8` | Açık, camvari |
| `dim` | `#201a2d` | `#c8afff` | Koyu mor |
| `midnight` | `#121218` | **`#ffc850` altın** | Varsayılan; mor değil! |
| `glass` | `#e9e0ce → #f7f2e8 → #e8deca` | `#b88a45` / gönder `#1d212a → #0d0f14` | 20-32 px blur |
| `pistachio` | `#d3e7c9` / kart `#e6f3de` | `#67a071` / `#386b46` | Yumuşak yeşil |
| `rose` | `#f5d6df` / kart `#fbe8ec` | `#ca7b96` / `#9c4866` | Yumuşak pembe |

**Token kümesi:** `appBg, cardBg, cardBorder, cardShadow, dateText, dayText, entryBg, entryText, entryTime, inputBubbleBg, sendBg, modalBg, highlight, navBorder, secondaryText` (v120'de ~60 token vardır; Flutter tarafında `ThemeToken` sınıfıyla karşılanır).

### 9.2 Premium kararı (YENİ — v120'de kilit yoktu)

Kullanıcı onayıyla `pistachio` ve `rose` Flutter sürümünde premium yapılır:

| Tema | SKU | Rewarded alternatifi |
|---|---|---|
| pistachio | `theme_pistachio` | 1 rewarded → 7 gün erişim |
| rose | `theme_rose` | 1 rewarded → 7 gün erişim |

- Süre anahtarı: `memoria_theme_reward_until` (epoch ms, secure storage).
- Satın alma kalıcıdır; rewarded 7 günlüktür; kalıcı olan üstünlük sağlar.
- **Davranış farkı:** v120'de bu temalar ücretsizdi. Bu, Flutter sürümünün bilinçli yeni özelliğidir; Store listemesinde açıkça belirtilir.

---

## 10. UI/UX ve KART AKIŞI (v120 GERÇEĞİ)

| Özellik | Gerçek davranış |
|---|---|
| Yatay kaydırma | ±1 gün (`addDays`) |
| Dikey kaydırma | **±1 yıl** (`addYears`, artık yıl güvenli) |
| Eşik | 55 px; 8 px üzerinde swipe/scroll ayrımı |
| Animasyon | 400 ms kaydırma + 50 ms reset |
| Kartlar arası boşluk | 14 px |
| "Çıt" sesi | 55 px eşiğinde tek seferlik (`triggerNotchSound`) |
| Scroll koruması | `.entries-container` içinde kaydırılabilir liste varsa dikey gesture scroll'a bırakılır |
| Odak | Input'a dokunulduğunda klavye açılır; kart/dış alana dokununca `blur()` |
| Görünümler | `day` (kart) ve `timeline` (özet akış + native ad) |

Flutter karşılığı: `PageView` (yatay gün) + dikey `PageView` veya özel `GestureDetector` ile yıl geçişi; 55 px eşik, 400 ms `AnimationController`, `HapticFeedback.selectionClick`.

### 10.1 Geri tuşu sırası

Popover → Modal → Klavye → Çıkış onayı (`PopScope` ile elle yönetilir).

---

## 11. DİL DESTEĞİ

**6 dil:** `tr`, `en`, `de`, `ja`, `ko`, `zh` (`translations.js` doğrulandı; `pt` YOK).

- Varsayılan: cihaz dili, yoksa `en`.
- `dateKey` tüm dillerde `YYYY-MM-DD` kalır.
- Tarih gösterimi dile göre: `ja/zh → Y.M.D`, `ko → Y.M.D`, `en → M.D.Y`, diğer → `D.M.Y`.
- Çöküş ekranı ve tüm modallar 6 dilde.

---

## 12. REKLAM VE GELİR MOTORU (YENİ GEREKSİNİM)

### 12.1 Gerçek AdMob altyapısı

APK'da `@memoria/capacitor-admob-nextgen` eklentisi var. Reklam kimlikleri (deneysel Kotlin projedeki `AdManager.kt`'den — yayın öncesi Play Console'dan doğrulanır):

| Tür | ID |
|---|---|
| App ID | `ca-app-pub-6545380642869030~9706894810` |
| Interstitial | `ca-app-pub-6545380642869030/8612431220` |
| Native | `ca-app-pub-6545380642869030/8100661842` |
| Test interstitial | `ca-app-pub-3940256099942544/1033173712` |
| Test native | `ca-app-pub-3940256099942544/2247696110` |

UMP onayı (`UserMessagingPlatform`) zorunludur; onay yoksa reklam isteği atılmaz.

### 12.2 3-5 kadans motoru (kullanıcı onayıyla eklendi)

```dart
class AdCadenceEngine {
  final Set<String> _visitedDates = {};
  int _distinctSwipesToday = 0;
  int _adsShownToday = 0;
  bool _keyboardVisible = false;
  static const _first = 3, _interval = 5, _dailyCap = 12;

  void onDateChanged(String key) {
    if (!_visitedDates.add(key)) return;   // geri dönüş → saymaz
    if (_keyboardVisible) return;           // yazarken asla
    _distinctSwipesToday++;
    final threshold = _first + _interval * _adsShownToday;
    if (_distinctSwipesToday < threshold || _adsShownToday >= _dailyCap) return;
    if (!_interstitial.isReady) { _interstitial.load(); return; }
    _adsShownToday++;
    _interstitial.show();
    _preloadNext();
  }
  void onNewLocalDay() { _visitedDates.clear(); _distinctSwipesToday = 0; _adsShownToday = 0; }
}
```

- 1. reklam 3. farklı tarihte, sonra her 5 yeni tarihte bir.
- Aynı güne dönüş sayaç artırmaz; klavye açıkken reklam ertelenir.
- Yerel gün değişiminde sayaçlar sıfırlanır; günlük üst sınır 12.
- Timeline görünümünde native ad; "rastgele anı" ve görünüm değiştirme aksiyonlarında interstitial (v120 davranışıyla uyumlu).

### 12.3 Ödüllü premium

Rewarded izlenirse `memoria_theme_reward_until = now + 7 days`; SKU satın alımı ömür boyu. Restore purchases zorunludur. Safe Mode / migrasyon / PIN ekranı açıkken reklam gösterilmez.

---

## 13. EDGE-CASE MATRİSİ

| # | Durum | Davranış |
|---|---|---|
| E1 | Arka plandan dönüş | Kilit süresi aşıldıysa kilit; yazı taslağı korunur |
| E2 | Cihaz döndü / katlandı | `dateKey` bazlı konum; metin kaybolmaz |
| E3 | Klavye açıkken reklam | Ertelenir |
| E4 | Yedek > 256 MB | İşlem başlamadan hata |
| E5 | Bozuk fotoğraf | Atlanır, not kurtarılır |
| E6 | Disk dolu | Fotoğraf başarısız, not kaydedilir |
| E7 | Saat değişti | `dateKey` yerel güne göre |
| E8 | ID hem sayı hem string | `String(id)` ile karşılaştır |
| E9 | Aynı güne iki yedek | Yerel / Yedek / Birleştir |
| E10 | Reklam yüklenemedi | Sessiz atlanır; sayaç yakılmaz |
| E11 | Premium süresi bitti | Varsayılana döner, veri etkilenmez |
| E12 | Migrasyon başarısız | Veri silinmez, JSON import önerilir |

---

## 14. HATA, ÇÖKÜŞ VE GÜVENLİ MOD

`FlutterError.onError` + `PlatformDispatcher.instance.onError` + özel `ErrorWidget.builder`. Çöküş ekranı 6 dilde "Bir Şeyler Ters Gitti" + *Hata Detayını Kopyala* + *Güvenli Modda Başlat*.

**Güvenli Mod** yalnızca şunları sıfırlar: `selected_theme`, `glass_blur_sigma`, `sound_enabled`, `haptics_enabled`, `animations_enabled`, `note_text_size`.

**Asla dokunulmaz:** günlük veriler, Keystore anahtarı, fotoğraflar, PIN, satın almalar, `themeRewardUntil`, migrasyon bayrağı.

---

## 15. MİMARİ VE KLASÖR DÜZENİ

```
lib/
├── core/
│   ├── constants/     # app_constants, crypto_constants, theme_tokens
│   ├── crypto/        # aes_gcm, pbkdf2, legacy_xor, key_manager, backup_codec
│   ├── error/         # failures, global_error_handler, crash_screen, safe_mode
│   └── utils/         # date_utils, haptics, file_utils
├── data/
│   ├── datasources/   # local_database, secure_storage, backup_storage, ad_datasource
│   ├── models/        # journal_entry, day_record, backup_model, theme_config
│   ├── migration/     # legacy_migration_service, legacy_bridge (MethodChannel)
│   └── repositories/  # journal_repository_impl, theme_repository_impl, ...
├── domain/
│   ├── entities/      # journal_entry, theme_entity, entitlement
│   ├── repositories/  # soyut sözleşmeler (paketsiz)
│   └── usecases/      # save_entry, export_backup, import_backup, evaluate_ad_cadence...
└── presentation/
    ├── blocs/         # journal, theme, ad, lock, monetization
    ├── screens/       # splash, home_deck, settings
    ├── widgets/       # day_card, composer_bar, popover_menu
    └── modals/        # calendar, search, backup, pin, crash
```

Bağımlılık yönü: `presentation → domain ← data`, `core` saf Dart. `domain` paket import etmez.

---

## 16. SÖZLEŞMELER

```dart
abstract interface class JournalRepository {
  Stream<JournalEntries> watchAll();
  Future<JournalEntries> snapshot();
  Future<void> upsertDay(String dateKey, List<JournalEntry> entries);
  Future<BackupResult> exportBackup();
  Future<ImportSummary> importBackup(String path);
}

abstract interface class SecurityRepository {
  Future<bool> hasPin();
  Future<void> setPin(String pin);          // PBKDF2 210.000
  Future<bool> verifyPin(String pin);
  Future<bool> authenticateBiometric();
}

abstract interface class MonetizationRepository {
  void preloadInterstitial();
  Future<bool> showInterstitialIfReady();
  Future<RewardResult> showRewarded(ThemeId theme);
  Stream<Set<Entitlement>> watchEntitlements();
}
```

---

## 17. TEST STRATEJİSİ

| Seviye | Zorunlu test |
|---|---|
| Unit | PIN hash v120 ile aynı (210.000), XOR çözme, AES-GCM AAD=dateKey, kadans 3/8/13, yedek v1+v2 parse |
| Golden | 6 tema, kart, composer, çöküş ekranı |
| Widget | Geri tuşu sırası, klavye yükselme, 55 px eşik |
| Integration | v120 JSON yedeği → import → doğruluk; migrasyon köprüsü (gerçek cihaz) |
| Performans | ≥60 FPS, jank <%1 |

**Fixture:** v120'den alınmış gerçek bir JSON yedek `test/fixtures/` altına konur (içerik anonimleştirilir).

---

## 18. YOL HARİTASI

| Faz | Kapsam | Çıkış kriteri |
|---|---|---|
| **0 — Zemin** | pubspec, gradle/manifest/iOS, main.dart temizliği | `flutter analyze` temiz |
| **1 — Crypto & Data** | AES-GCM(210k PIN, AAD=date), XOR, backup codec, sqflite, modeller | Unit testler yeşil, v120 yedeği parse ediliyor |
| **1.5 — Migration** | Kotlin köprüsü, Keystore + IndexedDB okuma | Gerçek v120 cihazda notlar aktarılıyor |
| **2 — Domain & Journal** | Repository, use-case, BLoC | CRUD + yedek testleri |
| **3 — UI & Tema** | 6 tema, kart destesi, takvim, modallar | Golden testler, 60 FPS |
| **4 — Güvenlik** | PIN, biyometri, kilit | Kilit akışı testleri |
| **5 — Ads & IAP** | 3-5 kadans, UMP, rewarded, SKU | Kadans testleri, restore purchases |
| **6 — Safe Mode & i18n** | Crash ekranı, 6 dil | Güvenli mod veri koruması |
| **7 — Yayın** | İmza, versionCode, internal testing → prod | Store güncellemesi başarılı |

---

## 19. RİSKLER

| Risk | Azaltma |
|---|---|
| v120 verisi okunamaz | Faz 1.5 zorunlu; JSON yedek yolu; internal testing |
| AAD/iterasyon hatası | Sabitler tek dosyada + golden fixture testi |
| Reklam IDs yanlış | Play Console'dan doğrula; test ID ile başla |
| Premium tema davranış farkı | Store listemesinde açıkça duyur |
| Application ID değişirse güncelleme bozulur | `com.memoriacards.app` sabit |
| 600.000/210.000 karışıklığı | PRD v3 referans; kodda `crypto_constants.dart` |

---

## 20. KABUL KRİTERLERİ

- [ ] `flutter analyze` 0 issue, `flutter test` yeşil
- [ ] v120 JSON yedeği (`memoria-full v1` ve `memoria v2`) Flutter'da açılıyor
- [ ] PIN hash'i 210.000 iterasyonla v120 ile aynı çıkıyor
- [ ] AES-GCM AAD = `dateKey`; eski XOR veri çözülebiliyor
- [ ] 6 tema adı/renkleri v120 ile aynı (midnight altın `#ffc850`)
- [ ] 6 dil; yatay gün + dikey yıl; 55 px eşik
- [ ] Gerçek v120 cihazda migrasyon başarılı
- [ ] 3-5 kadans, klavyede reklam yok, rewarded 7 gün
- [ ] Safe Mode sonrası veri birebir korunuyor
- [ ] `applicationId = com.memoriacards.app`, versionCode mevcutten büyük

---

## 21. EK A — MASTER PROMPT (DEVAM KOMUTU)

```
PRD v3.0'ı (memoria_flutter_prd_master.md) tek doğruluk kaynağı olarak kabul et.
Yalnızca C:\Users\benhi\OneDrive\Desktop\memoria_flutter klasöründe çalış.

Faz 0 ve Faz 1'i uygula:
1) pubspec.yaml eksik paketleri ekle; android/build.gradle,
   AndroidManifest.xml ve iOS Info.plist düzeltmelerini yap;
   lib/main.dart ve test/widget_test.dart'i temizle.
2) lib/core/constants ve lib/core/crypto altında:
   - crypto_constants.dart: PIN_ITERATIONS=210000, AAD=dateKey kuralı,
     LEGACY_XOR_KEY="local_diary_user" (600000 veya sabit AAD stringi YOK)
   - pbkdf2.dart, aes_gcm.dart, legacy_xor.dart, key_manager.dart,
     backup_codec.dart (memoria-full v1 + memoria v2, 256 MB)
3) lib/data/models: JournalEntry, DayRecord, BackupModel (dateKey→Entry[]).
4) lib/data/datasources: secure_storage.dart, local_database.dart (sqflite).
5) Unit test yaz; fixture olarak gerçek v120 yedeğini kullan.

Kurallar: eski projelere dokunma; 210000, AAD=dateKey, com.memoriacards.app
değerlerini değiştirme; Safe Mode kapsamına veri/anahtar ekleme.
```

---

**Son not:** Bu doküman uygulamanın yeniden yazımı için bağlayıcı kontrattır. Kod ile çelişirse kod düzeltilir; şartname ancak yeni bir doğrulama yapılıp sürüm yükseltilerek değiştirilir.
