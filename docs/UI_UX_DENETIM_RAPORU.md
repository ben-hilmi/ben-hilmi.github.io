# Memoria — Profesyonel UI/UX Denetim Raporu

**Tarih:** 21.11.2026
**Kapsam:** 6 tema · 6 ekran · 7 modal · 13 widget + global tema/şema katmanı
**Referanslar:** Apple Human Interface Guidelines, Material 3, WCAG 2.1 AA, yayınlanan v120 Vite çıktısıyla birebir parity sözleşmesi (`docs/PARITY_CONTRACT.md`)
**Yöntem:** Kaynak kod satır satır incelemesi; kontrast oranları sRGB bağıl parlaklık formülüyle bağımsız script ile ölçüldü; değişken font davranışı Flutter 3.50 üzerinde çalışan bir test ile doğrulandı; önceki oturumda emülatör üzerinde tema/eksen davranışı gözlemlendi. Bu rapor ekran görüntüsü içermez; bulgular kod ve ölçüm kaynaklıdır.

---

## 1. Yönetici Özeti

Memoria'nın tasarım sistemi **mimari olarak güçlü**: renkler tek bir `ThemeTokens` sözlüğünde toplanmış, 6 tema aynı arayüzü paylaşıyor, Material 3 şeması kapsamlı biçimde türetiliyor, `accessibleAccentFill` algoritması vurgulu butonlarda ≥4.5:1 kontrastı matematiksel olarak garanti ediyor, `reduceMotion`, `Semantics` ve dokunma hedefleri büyük ölçüde gözetilmiş. Ekran, modal ve widget dosyalarının çoğunda `Color(0xFF…)` literal'i yok.

Buna karşın **5 sistemik sorun** tüm temaları ve pencereleri etkiliyor:

| # | Bulgu | Önem | Durum |
|---|---|---|---|
| 1 | **Değişken font ağırlık kalıtımı:** `TextStyle(fontWeight: w600/w700)` çağrıları, atadan gelen `fontVariations: [wght 400]` nedeniyle görsel olarak **w400** çıkıyor | P0 | Test ile doğrulandı |
| 2 | **Yıl etiketi kontrastı 6 temanın 5'inde AA altında** (1.80–3.42:1) | P0 | Ölçüldü |
| 3 | **Glass temasında dolu buton/FAB metni 4.04:1** — gradyan için seçilen koyu metin, düz `highlight` zemininde eşiğin altında | P0 | Ölçüldü |
| 4 | **Scrim/blur üç ayrı dilde:** ortak kabuk `blur 6`, onboarding `blur 14` + `Colors.black .78`, token `modalBlur` (30–32) ise hiç kullanılmıyor | P1 | Kaynak taraması |
| 5 | **44dp dokunma ihlalleri:** MorphFab 40×40, yıl hayaleti ~22px, takvim gün `minHeight 40` | P1 | Kaynak taraması |

Ek olarak açık temalarda (özellikle **blossom, glass, light**) ikincil metin/ikon token'ları (`extras.modalSubtext`, `accentEdge`, `highlight`) tekrar tekrar 3–4.5:1 aralığına düşüyor; bu, tek bir ")koyu/yeterli kontrastlı ikincil metin" token'ı eksikliğinin sonucu.

**Genel değerlendirme:** Renk *seçimi* başarılı, renk *kullanımı* (semantik rol + kontrast garantisi) ise dağınık. Tipografi ve katman dili, token zenginliğine rağmen tek bir kaynakta birleşmediği için parçalı görünüyor.

---

## 2. Yöntem ve Eşikler

| Kriter | Kaynak | Eşik |
|---|---|---|
| Normal metin kontrastı | WCAG 2.1 AA | ≥ 4.5:1 |
| Büyük metin (≥18px veya ≥14px bold) / UI bileşeni | WCAG 2.1 AA | ≥ 3:1 |
| Dokunma hedefi | Apple HIG 44×44pt / Material 3 48×48dp (proje standardı 44) | ≥ 44dp |
| Dinamik metin | WCAG 1.4.4 / Apple Dynamic Type | Kısıtlanmamalı |
| Hareket azaltma | Apple/Material | `reduceMotion` uyulmalı |

Kontrast ölçümlerinde alpha'lar arka yüzeye (cardBg / appBg / modalBg) bileştirildi; `Shadow`, `BackdropFilter` ve Material overlay'leri hesaba katılmadı. Bu nedenle rapordaki düşük oranlar "en kötü durum" değil, **token çiftinin kendi değeridir**.

---

## 3. Global Tasarım Sistemi

### 3.1 Token mimarisi

| Katman | Dosya | Rol |
|---|---|---|
| Ana palet + M3 şema | `lib/core/constants/theme_tokens.dart` | 6 tema, `toThemeData()` eşlemesi |
|Ek yüzey token'ları | `lib/core/constants/theme_extras.dart` | modal, ghost, kontrol, chrome, blob |
| Aksan matematiği | `lib/core/constants/theme_accents.dart` | `accessibleAccentFill`, gradyan, kontrast |
| Geometri | `lib/core/constants/memoria_geometry.dart` | radius, 44dp hedef, modal/PIN ölçüleri |
| Not kimlikleri | `lib/core/constants/entry_accents.dart` | 5 renk, rail/surface ayrımı |
| Anlamsal renkler | `lib/core/constants/semantic_colors.dart` | başarı/uyarı, tema duyarlı |
| Global uygulama | `lib/app.dart:196-213, 264-288` | `SystemUiOverlayStyle`, `AnimatedTheme`, `MaterialApp` |

Pozitif: `ThemeData` içinde `CardThemeData.surfaceTintColor = transparent`, `DialogThemeData.surfaceTintColor = transparent` ve `elevation: 0` ayarları Material 3'ün istenmeyen tonlamasını engelliyor — bilinçli ve doğru bir karar (`theme_tokens.dart:359-401`).

### 3.2 Tema paletleri (ölçülen ana yüzeyler)

| Tema | appBg | cardBg | cardBgFocus | dateText | dayText | entryText | entryTime | secondaryText | highlight | yearLabel |
|---|---|---|---|---|---|---|---|---|---|---|
| **sage** | `#131B15` | `#1C2B20` | `#233528` | `#EAF5EC` | `#A8B99F` .82 | `#EAF5EC` | `#95B59E` | `#A3C2B0` | `#A8B99F` | `#A8B99F` .35 |
| **light** | `#EEEDF3` | `#F7F6FA` | `#FCFBFE` | `#1E143C` .9 | `#503C8C` .85 | `#0A0814` .98 | `#71687E` | `#6E657D` | `#6D50AD` | `#503C8C` .35 |
| **dim** | `#211E2A` | `#2B2736` | `#3B2F4C` | `#FFFFFF` .92 | `#FFFFFF` .55 | `#F0EDF5` | `#B9B1C7` | `#BDB5CA` | `#C8AFFF` | `#FFFFFF` .28 |
| **midnight** | `#18181D` | `#23242A` | `#292A31` | `#FFFFFF` .95 | `#FFC850` .80 | `#EEEFF2` | `#A5A5AF` | `#C0BBC8` | `#FFC850` | `#FFC850` .45 |
| **glass** | `#F6F1E7` + gradyan | `#F8F2E5` .64 + blur 16 | `#FAF5E9` .82 | `#272118` .96 | `#5B4C36` .85 | `#231E17` .98 | `#796548` | `#6D604D` | `#946B31` | `#5B4C36` .58 |
| **blossom** | `#FFF8F5` | `#FCECF1` | `#F9DFE8` | `#3D2635` | `#AD3F64` | `#3D2635` | `#AD3F64` | `#AD3F64` | `#E85D88` | `#5A3C4B` .40 |

Not: **blossom**'da `dayText = entryTime = secondaryText = #AD3F64`. Tek bir aksan rengi üç semantik rolü birden dolduruyor; hiyerarşi renk üzerinden kurulamıyor (yalnızca boyut/ağırlıkla kuruluyor — ve ağırlık da §3.6 nedeniyle düzleşiyor).

### 3.3 Kontrast matrisi (kartezyen ölçüm)

| Tema | date / card | day / card | entry / card | time / card | secondary / card | **year / appBg** | placeholder / input | danger / card |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| sage | 12.12 | 5.75 | 14.56 | 7.24 | 8.44 | **2.16** ❌ | 6.59 | 5.93 |
| light | 13.52 | 5.87 | 18.80 | 5.08 | 5.31 | **1.80** ❌ | 5.00 | 6.41 |
| dim | 13.78 | 5.97 | 13.80 | 7.72 | 8.06 | **2.62** ❌ | 5.98 | 6.52 |
| midnight | 15.44 | 7.56 | 14.77 | 6.92 | 9.03 | **3.42** ⚠️ | 7.11 | 7.90 |
| glass | 14.20 | 5.31 | 15.50 | 5.20 | 5.74 | **2.79** ❌ | 5.61 | 5.55 |
| blossom | 13.23 | 5.21 | 13.23 | 5.21 | 5.21 | **2.05** ❌ | 5.53 | 6.15 |

**Okuma:** Birincil metinler (tarih, not gövdesi, saat, ikincil metin, hata) **6 temanın tamamında AA eşiğini geçiyor**. Tek istisna yıl etiketleri. Yıl göstergesi bilgi taşıdığı için (hangi yılda olunduğu) dekoratif sayılamaz; en az 3:1, tercihen 4.5:1 hedeflenmeli. `yearLabel` alpha'sı sage .35 → .55, light .35 → .55, dim .28 → .50, midnight .45 → .60, glass .58 → .75, blossom .40 → .60 yükseltildiğinde bu sorun kapanır ve Vite görsel karakteri büyük ölçüde korunur.

### 3.4 Aksan / buton kontrastı

`accessibleAccentFill` (`theme_accents.dart:81-119`) gradyanın **en kötü noktasında** ≥4.5:1 seçecek şekilde beyaz/koyu metin ve gradyan uçlarını ayarlıyor. Ölçüm sonuçları:

| Tema | Seçilen metin | Gradyan min. | **Düz `highlight` üzerinde** | Sonuç |
|---|---|---:|---:|---|
| light | `#FFFFFF` | 6.46 | 6.46 | ✅ |
| sage | `#16120B` | 4.57 | 9.52 | ✅ |
| dim | `#16120B` | 5.32 | 10.40 | ✅ |
| midnight | `#16120B` | 5.34 | 12.86 | ✅ |
| **glass** | `#16120B` | 4.57 | **4.04** | ❌ 14px buton metni için AA altı |
| blossom | `#16120B` | 4.53 | 5.89 | ✅ (marjinal) |

**Kök neden:** glass için algoritma gradyanın `edge` ucunu (`#B88A45`) kullanırken `ThemeData.filledButtonTheme` ve FAB zeminleri düz `highlight` (`#946B31`, `theme_tokens.dart:188-191, 288`) kullanıyor. İki zemin aynı değil.

**Öneri:** `filledStyle.backgroundColor` ve FAB `backgroundColor` için `accessibleAccentFill(id).start/end` gradyanını kullanın (review kabul butonu ve onboarding CTA zaten bunu yapıyor — `review_modal.dart:100-102`, `onboarding_modal.dart:1638-1642`); ya da glass için `highlight` değerini gradyanın daha açık ucuna (`#B88A45`) eşitleyin.

Ayrıca `snackBarTheme.actionTextColor: highlight` (`theme_tokens.dart:405`) `cardBgFocus` zemininde blossom'da ≈2.6:1 veriyor — aynı düzeltme kapsamına alınmalı.

### 3.5 Material 3 eşlemesi

| M3 rolü | Atanan token | Değerlendirme |
|---|---|---|
| `primary` / `onPrimary` | `highlight` / `accessibleAccentFill.color` | Glass dışında iyi; §3.4 |
| `primaryContainer` / `onPrimaryContainer` | `accentSoft` (%12 aksan) / `entryText` | `accentSoft` alpha'lı olduğu için efektif zemin themesel; okunabilirlik yüksek |
| `surface` / `onSurface` | `cardBg` / `entryText` | Doğru; glass'te alpha'lı surface bilinçli |
| `outline` / `outlineVariant` | `navBorder` / `cardBorder` | UI bileşeni 3:1 eşiği için bazı temalarda zayıf (blossom timeline border 2.90) |
| `error` / `onError` | `danger` / koyu-açık sabit | Uygun |
| `scrim` | `appBg` | **Kullanılmıyor** — modal kabukları `extras.modalOverlay` kullanıyor; ölü atama |
| Buton min. boyut | 88×44 | ✅ Material 3'ün 48dp'si yerine proje standardı 44 |
| FAB elevation | 0 | ✅ Kart/modal ile aynı düz katman dili |

`ColorScheme.fromSeed(seedColor: highlight)` çağrısı yapılıp sonra neredeyse tüm roller `copyWith` ile eziliyor (`theme_tokens.dart:141-173`). Bu, gereksiz bir tonal palet üretimi; ya seed tamamen kaldırılmalı ya da en azından `surfaceTint` davranışı dokümante edilmeli. Şu an okuyucu için yanıltıcı.

### 3.6 Tipografi — **P0: doğrulanmış ağırlık hatası**

Font: `Outfit-Variable.ttf`, pubspec'te 100–900 arası 9 ayrı `weight` kaydı (`pubspec.yaml:59-79`); tema yardımcısı hem `fontWeight` hem `FontVariation('wght', …)` uyguluyor (`theme_tokens.dart:467-482`).

`TextStyle.copyWith`/Dart merge davranışı: child `fontVariations: null` ise **parent'ın `fontVariations` değeri korunur** (`text_style.dart:929`). Widget'ların çoğu `TextStyle(fontWeight: FontWeight.w600)` gibi yeni bir stil oluşturuyor. Flutter 3.50'de gerçek fontla ölçüm:

```
w400 + var(wght=400) → 260.44 px
w600 + var(wght=400) → 260.44 px   ← fontWeight İĞNORE EDİLDİ
w600 + var(wght=600) → 264.32 px
w700 + var(wght=700) → 267.76 px
```

Yani `ThemeData.textTheme.bodyMedium` (wght=400) devralan bir `Text`, `fontWeight: w700` verse bile **w400 olarak çiziliyor**. Bu, rapordaki tüm "w600/w700" ibarelerinin fiilen geçerli olmadığı anlamına gelir; görsel hiyerarşi, vurgulu sayılar, başlıklar ve BUTONLAR düzleşiyor.

**Öneri (tek noktadan çözüm):** `DefaultTextStyle`'ın varyasyonunu kaldırın — `ThemeData.textTheme` stillerinde `fontVariations` yerine yalnızca `fontWeight` bırakın (pubspec'te 9 ağırlık kaydı zaten var); ya da tüm widget stillerini merkezi bir `_outfit(...)` yardımcısına bağlayıp her çağrıda `fontVariations: [FontVariation('wght', weight.toDouble())]` iletin. İkinci seçenek Vite çıktısıyla birebir ağırlık değerlerini (450/480 gibi — `timeline_modal.dart:508-517`) korumak için daha güvenlidir.

### 3.7 Geometri ve dokunma hedefleri

İyi: `minimumTouchTarget = 44`, nav 44, composer 48/44, PIN tuşu 68, modal kapatma 48, takvim hücresi 44, yıl seçici 44, toast aksiyonu 44.

İhlaller:

| Öğe | Yer | Ölçü |
|---|---|---|
| MorphFab | `deck_widgets.dart:203-205, 164-172` | 40×40 |
| Yıl hayaleti (tıklanabilir) | `home_deck.dart:1000-1058, 1015-1021` | 22px yükseklik |
| Takvim gün konteyneri | `calendar_modal.dart:759` | `minHeight: 40` (grid 46 olduğu için fiilen 46) |
| Dil seçici / timeout satırı | `settings_screen.dart:521-538`, `settings_components.dart:1054-1061` | ~44 sınırında, `minHeight` yok |
| Composer tek satır giriş | `composer_bar.dart:228` | ~43–44 garanti edilmiyor |

Ayrıca `composer_bar.dart:153` kompakt eşiği `width <= 600` kullanırken `MemoriaGeometry.isCompact()` `<=360` veya landscape `<=520` diyor (`memoria_geometry.dart:159-162`). 360–600px aralığında iki farklı yerleşim mantığı çalışıyor.

### 3.8 Opaklık, blur, katman, gölge, kenarlık

- **Blur dili 4 ayrı kaynakta:** kart `cardBlur` (yalnız glass, 16 — `day_card.dart:218-228`), toast/menü `modalBlur` (30–32 — `memoria_toast.dart:191`, `day_entry_menu.dart:197`), modal scrim `modalScrimBlur` (6 — `app_dialog.dart:53-57`), onboarding/lightbox sabit 14/24/12 (`onboarding_modal.dart:158`, `storage_error_notice.dart:214,294`). `phoneBlur`, `tokens.modalBlur` çoı yerde ölü.
- **Alfa yığını:** zaten alpha'lı token'ın üstüne sabit alfa çarpanı — `timeline_view.dart:90` (`cardShadow(.35)`), `crash_screen.dart:209` (`accentSoft(.35)`), `home_deck.dart:1323,1347` (ghost `.55/.60` × extras alpha), `onboarding_modal.dart:1610` (`modalOverlay × .72`). Sonuç: midnight'te gölge efektif ~%5.6, glass'ta ~%1.8 — neredeyse görünmez.
- **Gölge ölçekleri:** kart 24–40 blur, modal kabuk 32/offset(0,12), onboarding 50–60/offset(0,25), timeline/search 6–8/offset(0,2), backup hiç yok. Tek bir `elevationLevel` token'ı yok.
- **Radius dili:** kart 28, modal 24/20, timeline kart 18, settings island 16, onboarding 6/10/12/16, takvim gün 14, buton 14, input 14/12, rozet 22/10. Apple HIG'nin "az sayıda, tutarlı köşe yarıçapı" ilkesiyle uyuşmuyor.
- **Kenarlık:** çoğu `Border.all(...)` genişlik belirtmediği için 1.0 varsayılan; istisnalar FAB 1.2, vurgu 1.2, seçili takvim 1.5, PIN noktası 2, focus 1.0/1.2/1.4. Focus halkasının kalınlığı ekrandan ekrana değişiyor.

---

## 4. Tema Bazlı Değerlendirme

### 4.1 sage — koyu yeşil, doğal
- **Güçlü:** Birincil metin kontrastları çok iyi (12.1 / 14.6 / 8.4). Koyu zeminde yumuşak aksan, sakin ve premium.
- **Riskler:** Yıl etiketi 2.16:1 (en düşüklerden biri). `accentStrong` (#5D7863) metin olarak 3.53:1 (takvim seçili yıl, FAB etiketi 2.69:1). Buton dolgusunda koyu metin (#16120B) kullanılması gerekiyor — algoritma doğru seçmiş.
- **Öneri:** `yearLabel` alpha .35→.55; FAB/takvimde `accentStrong` yerine `foreground` (= highlight) + beyaz/koyu kontrastlı metin; `focusOutline` zaten sage için %70 beyaz karışımlı — doğru, koruyun.

### 4.2 light — klasik açık mor
- **Güçlü:** En yüksek gövde kontrastı (18.8:1), buton 6.46:1.
- **Riskler:** Yıl 1.80:1 (en kötü). `extras.modalSubtext` 3.55:1 (review/backup/onboarding alt metinleri). `Colors.white` rehber ikonu (`settings_screen.dart:865`) 6.17 iyi; ancak POWERED metni `highlight` ile 6.12 — uygun.
- **Öneri:** Yıl .35→.55; `modalSubtext` koyulaştırılmalı (hedef ≥4.5).

### 4.3 dim — yumuşak koyu mor
- **Güçlü:** Aksan buton kontrastı 10.40:1, metinler 8:1 üzeri.
- **Riskler:** Yıl 2.62:1. `Colors.white` rehber ikonu 1.90:1 (`settings_screen.dart:865`) — **en kritik tema-bağımsız sabit renk hatası**. `accentStrong` FAB etiketi 3.38:1.
- **Öneri:** Sabit beyaz ikonu `accessibleAccentFill(t.id).color` ile değiştirin; yıl alpha .28→.50.

### 4.4 midnight — yüksek kontrastlı koyu
- **Güçlü:** En yüksek birincil kontrast (15.4:1), buton 12.86:1, semantic renkler 9.8:1 üzeri.
- **Riskler:** Yıl 3.42:1 — yalnızca "büyük metin" eşiğini geçiyor, 22px/w600 için sınırda. `Colors.white` rehber ikonu 1.54:1. Yatay geçişlerde ghost opaklığı .55 × extras alpha, efektif çok soluk. Onboarding scrim `Colors.black .78` bu temada `extras.modalOverlay` (.70) ile yarışıyor.
- **Öneri:** Yıl .45→.60; scrim'i tek kaynağa bağlayın; sabit beyazı kaldırın.

### 4.5 glass — krem/echre, tek gradyanlı ve tek blur'lü tema
- **Güçlü:** Distinct kimlik; `appBgGradient`, `cardBlur=16`, `accentEdge` ayrımı bilinçli.
- **Riskler (en fazla riskli tema):**
  - Dolu buton/FAB metni **4.04:1** (§3.4).
  - Yıl 2.79:1.
  - `extras.modalSubtext` 4.11:1; `highlight`/`accentSoft` 3.69:1 (settings seçili not görünümü); POWERED 4.27:1.
  - `accentEdge` metin olarak 2.78:1 (takvim hafta günü/gün sayısı).
  - `highlight` + `entryBg` ikon kontrastı 4.53 (sınırda).
- **Öneri:** Buton zeminini gradyana çevirin; `accentEdge` yalnızca dekoratif kenar olsun, metin için `foreground`/`accentStrong` kullanın; `modalSubtext` koyulaştırılsın.

### 4.6 blossom — pembe, en düşük kontrast marjı
- **Güçlü:** Sıcak, ayırt edici; `accessibleAccentFill` butonu 5.89:1.
- **Riskler:**
  - Yıl 2.05:1.
  - `dayText = entryTime = secondaryText = highlight` → üç semantik rol tek renk.
  - Timeline seçili border `highlight/cardBg` ≈2.90:1 → seçim yalnızca Semantics ile anlaşılır.
  - `highlight/accentSoft` 2.72:1 (settings seçili not görünümü), `highlight/modalBg` 3.10:1 (POWERED), `accentEdge` 3.09:1.
  - `t.highlight` hata butonu / storage notice 2.64:1 (AA ihlali).
  - Composer attachment ikonu `accentAlpha(.8)` 2.61:1 → 3:1 UI eşiği altı.
  - `Colors.white` rehber ikonu 3.31:1 (sınırda).
- **Öneri:** `foreground` (#AD3F64) zaten tanımlı — tüm ikincil metin/ikon/vurgu rollerinde `highlight` yerine `foreground` kullanın; seçili timeline border'ını `accentStrong` (#C94A73) yapın; yıl alpha .40→.60.

---

## 5. Ekran Bazlı Denetim

### 5.1 `home_deck.dart` — ana deste
- Renkler tamamen token'lı; tek tema-id dalı `lightMode = id == light|glass|blossom` → ghost opaklık .60/.55 (`1186-1192`). Yeni tema eklenirse yanlış kategoriye düşer; `t.isDark` kullanılmalı.
- Yıl sayısı 22px/w600/ls 1/`Shadow blur 18` (`1015-1022`); açılır tarih etiketi 13px/w600 (`1045-1053`).
- Hayalet gün numarası **42px/w300** (`deck_widgets.dart:266-275`) → yıl göstergesinden bile büyük; geçişte hiyerarşi tersine dönüyor.
- `appBgGradient` yalnızca glass'te (`1098-1104`); `BackdropFilter` yok, blur `DayCard`'a delege.
- **Erişilebilirlik:** yıl hedefi ~22px; FAB 40px. `journal.message` 12px, `height` yok — modal mesaj stiliyle satır ritmi farklı.
- **Pozitif:** yıl/gün hayaletleri key'li ve regresyon testi var; dikey jest yalnızca odak kartını taşıyor (önceki oturumda düzeltildi).

### 5.2 `timeline_view.dart`
- `fontFamily: 'Outfit'` açıkça yazan tek ekran (`41, 105, 115, 133`) ama `fontVariations` yok (§3.6).
- Not önizlemesi `entryText`/`entryTime` yerine `secondaryText` (`132`) → hiyerarşi/token tutarsızlığı.
- Seçili border `highlight` 1.5px; **blossom ≈2.90:1** (3:1 altı).
- Gölge `cardShadow.withValues(alpha:.35)` → alfa yığını; efektif gölge midnight %5.6, glass %1.8.
- Radius 18 (`modalRadiusCompact*.9`) — kart diliyle (28) uyumsuz. `minHeight 44` ✓.

### 5.3 `settings_screen.dart`
- Panel kabuğu `app_dialog.dart`'tan: `modalBg`, `modalBorder`, `modalShadow blur 32`, scrim blur 6.
- `Colors.white` rehber ikonu (`859-865`) — dim 1.90, midnight 1.54 (§4).
- `highlight` doğrudan ön plan: POWERED 10px/w700/ls1.2 (`930-937`) glass 4.27, blossom 3.10; seçili not görünümü (`360-367`) glass 3.69, blossom 2.72.
- 10/11px metinler yoğun; `textScaler` kısıtlanmadığı için büyütme çalışıyor ✅.
- Dil seçicisi `PopupMenuButton` (~44 sınırda) ile tanımlı ama kullanılmayan `SettingsLanguageChip` (44dp, token'lı) yan yana duruyor.

### 5.4 `settings/settings_components.dart`
- `SettingsThemeTile` arka planı **önizlenen** `theme.cardBg`, çerçevesi **mevcut** `tokens.highlight` (`202, 219-224`) — "hangisi aktif" sinyali karışıyor.
- `TextField.style` yalnızca renk veriyor (`983`) → font ailesi/boyutu kaybolabiliyor; modal Outfit 14 akışıyla uyuşmazlık.
- Switch pasif track `cardHeaderBorder.alpha(.8)` → midnight ~%5 alfa, neredeyse görünmez (`424-429`).
- `_LockModeTile` pasif `Opacity .5` (`760-761`) 12px metni soluklaştırıyor.
- Diğer satırlar 44/48/56/88dp ile disiplinli.

### 5.5 `legacy_migration_screen.dart`
- Kullanıcı teması yerine **sabit midnight** (`360-361`) — güvenli ekran için kasıtlı olabilir ama crash ile aynı karar tema sürekliliğini koparıyor.
- `textScaler.clamp(.85, 1.35)` (`374-375`) → WCAG 1.4.4 riski; 11px hata detayı büyütülemiyor.
- 3 gradyan, blur 14/24 gölge, shimmer `ShaderMask`; `reduceMotion` shimmer'ı durduruyor ✅. Kontrast midnight'te yeterli.

### 5.6 `crash_screen.dart`
- Aynı sabit midnight + aynı 1.35 ölçek limiti (`61-69`).
- Hata detayı `fontFamily: 'monospace'` 11px (`236-241`) — Outfit diliyle tutarsız; `Semantics(label: report.message)` tam metni vererek telafi ediyor ✅.
- `accentStrong + accessible onAccent` kombinasyonu ≥4.5 garantili (`287-292`) — doğru desen.
- `maxLines: 3` + ellipsis görsel kırpma yapıyor; erişilebilirlik etiketi doğru.

---

## 6. Modal Bazlı Denetim

### 6.1 `app_dialog.dart` — ortak kabuk
- Scrim `extras.modalOverlay` (`36`), blur `modalScrimBlur = 6` (`53-57`), panel `modalBg` + `modalBorder` 1 + `modalShadow blur 32/offset(0,12)` (`186-200`), radius 20/24 (`183-185`), maxWidth 420.
- `DialogThemeData` ise 24 + `accentBorder` diyor (`theme_tokens.dart:373-376`) → **token çelişkisi**.
- `DefaultTextStyle` = `bodyMedium` + `extras.modalText` + Outfit (`201-205`). `modalOut` (250ms) kullanılmıyor; `showMemoriaBottomSheet` (`121-150`) hiç çağrılmıyor ve blur uygulamıyor.
- **Öneri:** Tek scrim/blur kaynağı; border token birleştir; `ColorScheme.scrim` ya bağlansın ya kaldırılsın.

### 6.2 `review_modal.dart`
- Pozitif referans: kabul butonu `accessibleAccentFill` gradyanı + kontrastlı metin (`100-102, 168-191`), 44dp butonlar, 56px rozet.
- Red butonu `extras.modalSubtext` 13px (`225-229`) → light 3.55, glass 4.11, blossom 4.04: AA altı.
- Başlık 20/w700, açıklama 14/height1.55; font ailesi kabuktan devralıyor ✅.

### 6.3 `search_modal.dart`
- Başlık 19/w700 `dateText` (`200-205`) — review 20, timeline 17, backup 18, onboarding 22; ölçek dağınık.
- Input `extras.modalInputBg/Border`, focus `inputFocusBorder` genişlik 1 → ThemeData'ın 1.4'ü eziliyor (`249-265`).
- Sonuç kartı `entryBg` + `cardHeaderBorder` + `cardShadow(.35)` blur 8 (`423-451`), gölge alpha yığını.
- `t.cardShadow` yerine tek gölge token'ı önerilir.

### 6.4 `timeline_modal.dart`
- Başlık 17/w700 `entryText` (`224-231`), alt başlık 12 `entryTime`.
- Gün sayısı 15/w700 `foreground`, ay 10.5/w700 `entryTime` — sayı/ay ayrımı iyi.
- Gövde 14.5/w500 **+ `FontVariation.weight(450|480)`** (`508-517`) — değişken ekseni doğru kullanan tek yer; §3.6 düzeltmesi burada örnek alınmalı.
- Ruh hali `const TextStyle(fontSize: 13)` (`576`) renksiz → kabuktan `extras.modalText` alıyor, aynı karttaki saatten farklı renk.
- `extras.timelineDate/DateNum/DateMon/Count` token'ları ölü.

### 6.5 `calendar_modal.dart`
- En zengin etkileşim (swipe eşik 38/40, dikey 45, 800ms pencere), `reduceMotion` uyumlu ✅.
- **`accentEdge` metin olarak kullanımı** (`575, 671, 724`) → glass **2.78**, blossom **3.09**; 11–14px metin için AA altı.
- `Colors.white` fallback (`425, 504`) ve doğrudan (`722`) token atlaması.
- Gün konteyneri `minHeight: 40` (`759`) → 44 yapılmalı; grid 46 olduğu için şu an fiilen sorun yok ama kırılgan.
- Gölge `_softShadow` blur 8 + seçili hücre `spreadRadius 2`; seçili gün/yıl metni `accessibleAccentFill.color` (`857-859`) — doğru.

### 6.6 `backup_modal.dart`
- Parola alanı `extras.modalInput*`, focus width 1.2 (temada 1.4) (`540-569`).
- `extras.modalSubtext` 12–13px gövde → light/glass/blossom AA altı.
- Radius 12 (yerel) ile tema buton radius 14 yan yana.
- `barrierDismissible: false` + 44dp İptal butonu → güvenli çıkış var ✅. BoxShadow yok → diğer modallerden düz.

### 6.7 `onboarding_modal.dart`
- Ortak kabuğu **kullanmıyor**: `Colors.black .78` (koyu) / `extras.modalOverlay × .72` (açık) + sabit blur 14 (`156-161, 1609-1611`). Blossom'da efektif scrim ~.14 → hiyerarşi zayıf.
- Kart `modalBg` + `modalBorder` + `modalShadow blur 50–60/offset(0,25)`, maxWidth 440 (`179-207`) — diğer modallerden farklı genişlik ve çok daha agresif gölge.
- Başlık 22/w800/ls **-0.3** (`341-347`); dekoratif metinler 9–12px.
- `dotInactive = extras.modalHandle` (`1636`) → **1.31–1.92:1**, 8px göstergeler için görünmez.
- CTA `accessibleAccentFill` ✅; Atla/Geri/nokta/çip 44dp ✅.

---

## 7. Widget Bazlı Denetim

### 7.1 `day_card.dart`
- Token kullanımı örnek niteliğinde: `cardBackground/cardOutline/cardElevation`, koşullu `cardBlur`, `navButtonBg/Border`, `entryText/entryTime`, `EntryAccent`. `Color(0xFF…)` yok.
- İki katmanlı gölge (blur 40/28 + 24/12), highlight halkası blur14/spread4, görsel gölgesi blur14 (`112-123, 643-651, 829-835`).
- Nav butonları `hitSize = max(size, 44)` ✅; "..." menüsü 44×44 ✅.
- **Ruh hali metni renksiz** (`671`) → saatle yan yana ama DefaultTextStyle rengine düşüyor.
- Geçmiş yıl rozeti zemini `highlight`, metni `dateText` (`289-346`) → vurgu dili tutarsız.
- `plain` modda radius 0 + transparent border (`632`) → kart görsel dilinden kopuyor.

### 7.2 `composer_bar.dart`
- Kapsül `inputFocusBg/BubbleBg`, `entryText` 15/height1.3, hint 14, `caret` (`158-256`) — iyi.
- **Kompakt eşik 600** (`153`) vs geometry 360/520 → iki tanım (§3.7). `composerControlCompact = 42` tanımlı ama kullanılmıyor.
- Attachment ikonu `accentAlpha(id, .8)` (`270`) → blossom 2.61:1 (UI eşiği altı), glass 3.03 (sınırda).
- `sendBgGradient` ve `accentGradient()` ölü; gönderim düz `accent.start` (`482-499`). Kapsülde gölge yok (kart/toast'ta var) → katman dili farklı.

### 7.3 `deck_widgets.dart`
- **FAB 40×40** (`203-205`) ve `accentStrong` 10–11px etiket: sage 2.69, dim 3.38, blossom 3.56, midnight 3.91 → AA ihlali; "Dön" metninde ayrıca `.82` alpha (`142`) var.
- `id == 'blossom'` özel zemin dalı (`165-167`) → tema-id branch.
- Ghost 42/w300 ve 12/w600, açıkça Outfit (`273, 284`) — tutarlı ama §3.6 bağlamında `fontVariations` eksik.

### 7.4 `day_swipe_hint.dart`
- Ok `accentBorder → highlight` lerp + opaklık .5→.85, 2600ms nabız (`138-162, 151-157`); metin `dateText .85` (`178`).
- Açık temalarda (öz. glass) ipucu soluk kalabilir. Ok 24px sabit, metin 10–12px responsive → ölçek dengesiz.
- `IgnorePointer` ile dokunma geçiriyor ✅; `disableAnimations` kontrolü ✅.

### 7.5 `swipe_nudge_overlay.dart`
- **8 hardcoded renk** (`22-34`): surface ve ink tema-id switch ile yeniden tanımlanmış. Metin kontrastı 5.76–9.49 ✅ ama **surface ↔ kart `cardBgFocus` farkı 1.00–1.18** → yüzey karttan ayırt edilemiyor, ayrım yalnızca gölgeye dayanıyor.
- `tokens.modalBg` / `accentSoft` kullanılmalı.

### 7.6 `lock_screen.dart` / `lock_gate.dart`
- PIN 68×68 tuşlar ✅, noktalar 14px daire + `Semantics(value: pin.length)` ✅, buton 44 + `accessibleAccentFill` gradyanı ✅.
- `pinOverlayBlur = 25` ölü; `LockGate` zaten opak `appBg` ile kapatıyor ✅.
- Kilit süresi 13px ağırlıksız, hata 13px/w500 → aynı satırda iki ağırlık dili.

### 7.7 `memoria_blobs.dart`
- Midnight için 4 saat diliminde **token dışı RGBA** (`174-194`), diğer temalarda `extras.blob1/2/3` → iki renk kaynağı.
- Alfa × .6 çarpanı + `toStringAsFixed(3)` string dönüşümü (`197-202`) gereksiz; `withValues` tercih edilmeli.
- `RepaintBoundary`, `ExcludeSemantics`, `disableAnimations` ✅.

### 7.8 `memoria_toast.dart`
- `modalBlur` + `modalBg` + `accentBorder` + `extras.modalShadow` + `Semantics(liveRegion)` ✅; aksiyon 44×44 ✅.
- `compact` yalnızca neutral+action toast'ına uygulanıyor (`180-181`) → aynı katmanda 14/18 radius ve 12/16 padding karışık.
- `bottom 92` ve genişlik `min(88vw,360)` storage notice ile aynı ✅.

### 7.9 `storage_error_notice.dart`
- Hata bildirimi token'lı (çağıran `home_deck.dart:1476-1479` cardBgFocus/entryText/highlight) ama **gölge rengi kendi zemini** (`68`) → açık temada halo, koyuda görünmez.
- `buttonColor: t.highlight` → blossom 2.64:1 (AA ihlali), glass 4.38 (sınırda).
- **Lightbox tamamen token'sız:** `#000000 .82` scrim, `#FFFFFF .14/.24`, sigma 24/12 sabit (`199-203, 214, 294, 311`). Kapatma 48×48 ✅.
- Aynı dosyada iki farklı görsel sistem — bakım riski.

### 7.10 `day_entry_menu.dart`
- Blur `modalBlur`, panel `modalBg`, `extras.modalShadow` ✅; 48px kapatma, 44×44 renk hücresi, 44px satır ✅.
- Barrier yalnızca şeffaf `GestureDetector` (`57-61`) → scrim/blur yok; toast/lightbox'tan farklı.
- **3 renk (default + yellow + red) sunuluyor, kart 5 renk render ediyor** (`319-329` vs `day_card.dart:80-85`); kayıtlı blue/green/purple notlar "default" görünüyor. Aynı kimlik `rail` vs `surface` tonuyla çiziliyor.
- `defaultDot = navBorder` koyu temada neredeyse görünmez.

### 7.11 `full_card_native_ad.dart`
- Token'lı panel (`cardBgFocus`, `modalBg`, `extras.modalBorder`) ✅, `reduceMotion` ✅, 44dp kapatma ✅.
- Kapatma `IconButton` + `ConstrainedBox` → gerçek Material alanı ~52px ve daire bozulabilir; diğer kapatmalarda 48×48 `SizedBox` + `customBorder` kullanılıyor.
- `closeLabel ?? AppStrings.tr.close` (`221`) → 7 dilde Türkçe fallback.

### 7.12 `journal_photo.dart`
- Saf veri widget'ı; stil çağıranlarda (`day_card.dart:797-806`, `composer_bar.dart:408-417`). `cacheWidth` 160/256/768 ✅, hata durumunda placeholder ✅. Sorun yok.

---

## 8. Çapraz Kesin Tutarsızlıklar (öncelikli)

| # | Konu | Kanıt | Etki |
|---|---|---|---|
| 1 | `fontVariations` kalıtımı → tüm ağırlıklar w400 | `theme_tokens.dart:467-482` + test | **P0**, tüm ekranlar |
| 2 | Yıl etiketi AA altı (5/6 tema) | ölçüm tablosu | **P0** |
| 3 | Glass buton 4.04:1 | `theme_tokens.dart:188-191,288` | **P0** |
| 4 | Scrim/blur 3 dil, `modalBlur` ölü | `app_dialog.dart:53`, `onboarding_modal.dart:158`, `theme_tokens.dart:547` | P1 |
| 5 | `extras.modalSubtext` AA altı (light/glass/blossom) | modallar §5.2 | P1 |
| 6 | `accentEdge` metin kullanımı (glass 2.78) | `calendar_modal.dart:575,671,724` | P1 |
| 7 | Sabit renkler: 8 nudge + lightbox + onboarding scrim + `Colors.white` ikon | ilgili dosyalar | P1 |
| 8 | 44dp ihlalleri (FAB 40, yıl 22, takvim 40) | ilgili dosyalar | P1 |
| 9 | Blur dili 4 kaynak; alfa yığınları | §3.8 | P2 |
| 10 | Gölge/radius/focus genişliği ölçeği yok | §3.8 | P2 |
| 11 | 3 renk menü / 5 renk kart | `day_entry_menu.dart:319-329` | P2 |
| 12 | İki kompakt eşik (600 vs 360/520) | `composer_bar.dart:153` | P2 |
| 13 | Dosya sonuçları: gradyan token'ları ölü, `showMemoriaBottomSheet` ölü, extras alanları ölü | çeşitli | P3 |
| 14 | Crash/migration `textScaler 1.35` limiti | `crash_screen.dart:67-69` | P2 |
| 15 | Reklam kapatma Türkçe fallback | `full_card_native_ad.dart:221` | P3 |

---

## 9. Aksiyon Planı

### P0 — Hemen
1. Tipografi: `fontVariations` kalıtımını kırın; merkezi `_outfit` yardımcısını tüm ekran/modal/widget stillerine uygulayın. Doğrulama testi: `w600 + var(wght=600)` genişliği `w400`'ten farklı olmalı.
2. `yearLabel` alpha'larını yükseltin (hedef ≥3:1, tercihen 4.5:1).
3. Glass buton/FAB zeminini `accessibleAccentFill` gradyanına bağlayın; `snackBar.actionTextColor`'u gözden geçirin.
4. `settings_screen.dart:865` `Colors.white` → `accessibleAccentFill(t.id).color`.

### P1 — Bu sprint
5. Tek scrim/blur politikası: `showMemoriaDialog` + onboarding aynı `extras.modalOverlay` + tek blur token; `Colors.black .78` kaldırılsın.
6. `extras.modalSubtext` ve `accentEdge`/`highlight` metin kullanımlarını kontrastlı token'lara (`foreground`/`accentStrong`) çevirin.
7. MorphFab 40→44; yıl gesture alanına 44dp; takvim gün `minHeight 44`.
8. Nudge/lightbox renklerini token'lara taşıyın; 8 hardcoded değeri kaldırın.
9. Dialog border token çelişkisini birleştirin (`extras.modalBorder` mu `accentBorder` mu — biri seçilsin).

### P2 — Planlı
10. `elevationLevel` (kart/dialog/sheet/toast) ve radius ölçeği token'ları ekleyin; alfa yığınlarını kaldırın.
11. `composer_bar` kompakt eşiğini `MemoriaGeometry.isCompact`'e bağlayın; ölü `composerControlCompact`'i kullanın.
12. Not renk menüsünü 5 renge çıkarın; `rail`/`surface` ayrımını netleştirin.
13. Kapatma butonlarını tek bileşende birleştirin (48×48 + `customBorder`).
14. Crash/migration `maxScaleFactor` 1.35 → en az 1.8; 11px detay metnini 12–13px'e çıkarın.
15. Input dekorasyonunu tema `inputDecorationTheme` ile eşleştirin (search/backup/settings PIN).

### P3 — Temizlik
16. Ölü token/API'leri temizleyin: `sendBgGradient`, `accentGradient()`, `phoneBlur`, `showMemoriaBottomSheet`, `extras.timelineDate*`, `SettingsLanguageChip` ya da bağlayın.
17. Reklam kapatma label'ını dil parametresine bağlayın.
18. `ColorScheme.fromSeed` kullanımını ya kaldırın ya da gerekçesini dokümana yazın.

---

## 10. Apple HIG / Material 3 / Güncel Trend Değerlendirmesi

| Boyut | Mevcut | Değerlendirme |
|---|---|---|
| **Renk sistemi** | 6 tema, tek sözlük, aksan matematiği | ✅ Güçlü; Vite parity korunmuş |
| **Kontrast** | Birincil metinler AA+, ikincil/ikon roller dağınık | ⚠️ Kısmi — §3.3, §5.2 |
| **Tipografi** | Outfit Variable 100–900, zengin ölçek | ❌ Ağırlık kalıtımı hiyerarşiyi düzleştiriyor |
| **Dokunma** | Çoğu 44+, 3 istisna | ⚠️ |
| **Katman/derinlik** | Gölge + blur yoğun, 4 ayrı dil | ⚠️ Apple'ın "az ve anlamlı derinlik" ilkesinden uzak |
| **Cam efekti** | glass temada 16, toast 30–32, modal 6, onboarding 14, lightbox 24 | ⚠️ Tek bir cam dili yok; güncel trend "tutarlı frosted glass" |
| **Animasyon** | 350–400ms, easeOut, reduceMotion desteği | ✅ Olgun |
| **Material 3** | Kapsamlı şema, tonlama kapalı, 44dp buton | ✅ İyi; scrim ataması ve seed gereksiz |
| **Erişilebilirlik** | Semantics, liveRegion, hitSize, disableAnimations | ✅ Güçlü; textScaler limiti ve yıl hedefi istisna |
| **Bakım** | Token zenginliği ama ölü alanlar + theme-id branch'leri | ⚠️ |

**Son söz:** Uygulamanın görsel kimliği (özellikle glass ve midnight) rakiplerinden ayrışacak kadar karakterli. Yatırım yapılacak yer yeni renk eklemek değil; **mevcut 6 temanın aynı semantik rolleri aynı kontrastla kullanmasını sağlayan bir "rol → token" katmanı** ve **tek bir tipografi/katman kaynağı** oluşturmak. Bu yapıldığında 6 tema ve tüm pencereler tek bir tasarım dili konuşur.

---

## Ek A — Ölçüm doğrulama notları

- Kontrast scripti: `tool/contrast_audit.dart`, `tool/accent_contrast_audit.dart` (geçici; rapor sonrası kaldırıldı).
- Font doğrulama testi: gerçek `Outfit-Variable.ttf` `FontLoader` ile yüklenip `TextPainter` genişliği ölçüldü; sonuçlar §3.6'da.
- Kaynak taramaları: `lib/presentation/screens/` (6 dosya), `lib/presentation/modals/` (7 dosya), `lib/presentation/widgets/` (13 dosya) — tamamı satır satır.
- Rapor ölçüm anındaki kod durumunu belgeler. P0/P1 güvenlik, erişilebilirlik ve kalite kapıları bulguları ayrı commit'lerle uygulandı; P2 görsel/tutararlık temizlikleri (5 renkli not menüsü, yerelleştirilmiş reklam kapatma, ölü tanımlar) sonrasında tamamlandı. Yayın operasyonu maddeleri bu raporun kapsamı dışındadır.

## Ek B — En kritik dosya/satır işaretleri

| Dosya | Satır | Konu |
|---|---|---|
| `theme_tokens.dart` | 467-482 | `fontVariations` kalıtım kaynağı |
| `theme_tokens.dart` | 547, 587, 625, 665, 709, 750 | `yearLabel` alpha'ları |
| `theme_tokens.dart` | 188-191, 288 | Glass düz highlight buton zemini |
| `theme_tokens.dart` | 172 | Ölü `ColorScheme.scrim` |
| `app_dialog.dart` | 36, 53-57, 192 | Scrim/blur/border |
| `onboarding_modal.dart` | 158-161, 1609-1611 | `Colors.black .78`, blur 14 |
| `settings_screen.dart` | 865, 930-937 | Sabit beyaz, 10px POWERED |
| `deck_widgets.dart` | 203-205, 142 | FAB 40 + .82 metin |
| `swipe_nudge_overlay.dart` | 22-34 | 8 hardcoded renk |
| `storage_error_notice.dart` | 199-203, 214 | Token'sız lightbox |
| `calendar_modal.dart` | 575, 671, 724, 759 | `accentEdge` metin, minHeight 40 |
| `day_entry_menu.dart` | 319-329 | 3/5 renk tutarsızlığı |
