# Memoria — Ürün Tasarım Şartnamesi (Ne / Nerede / Nasıl)

Bu belge `docs/DESIGN_AUDIT.md` dosyasındaki 174 bulgunun **çözüm tarafıdır**.
Denetim "ne yanlış" diyorsa, bu belge "ne olmalı, nerede değişmeli, nasıl uygulanmalı" diyor.

**Okuma biçimi:** Her bölüm şu üç alanı içerir:
- **NE:** Hedeflenen durum ve ölçülebilir değerler.
- **NEREDE:** Değiştirilecek dosya(lar) / ekran(lar).
- **NASIL:** Uygulama adımı, kod şekli ve kabul kriteri.

> Hedef renk değerleri öneridir. Nihai kararı `contrast >= 4.5` (metin) ve `>= 3` (kontrol) CI testi verir.

---

## 0. Mevcut Durum → Hedef Durum Özeti

| Katman | Mevcut | Hedef |
|---|---|---|
| Renk | 4 paralel map, `id ==` istisnaları, 1.04:1 kontrol sınırı | 1 `ThemePalette`, rol bazlı token, otomatik kontrast |
| Tipografi | 21 font boyutu, 154 literal, emoji ikon | 5 kademeli `AppType`, tek ikon ailesi |
| Boşluk | 2–24px rastgele | 4/8 grid |
| Radius | 10 farklı değer | 3 seviye |
| Elevation | blur 6–60, offset 2–25 | 3 seviye |
| Motion | 13 süre + one-off'lar, 4 curve | 3 süre, 1 curve |
| Marka | 4 marka, 3 ürün adı | 1 tüy markası, "Memoria" |
| Navigasyon | Back yönetilmiyor | Her katman `PopScope` |
| Durum | Loading yok, toast 2 sistem | Skeleton + tek bildirim kanalı |
| Yerleşim | Mobil merkezli, geniş ekran sonradan eklenmiş | 360 / 840 / 1440 için üç net düzen |

---

## 1. Tasarım Vakfı (Design Foundation)

### 1.1 Renk Rolleri

**NE — rol tablosu**

| Rol | Tanım | Hedef kural |
|---|---|---|
| `accent` | Marka vurgusu (dolgu) | Temadan gelir, asla metin rengi olarak kullanılmaz |
| `accentOnFilled` | Dolgu üstü yazı/ikon | `accessibleAccentFill(t)` — tek kaynak; blossom'da **koyu** `#16120B` |
| `accentOnSurface` | Yüzey üstü vurgulu metin/ikon | Kontrast ≥4.5 olacak şekilde türetilir |
| `controlBorder` | Buton/switch/input sınırı | `onSurface @ 0.28`, kontrast ≥3 |
| `focusRing` | Klavye/fokus halkası | `accentOnSurface`, 2px, offset 2 |
| `success / warning / danger` | Semantik | `SemanticColors.for(t.isDark)`, tek fabrika |
| `surface / surfaceRaised / surfaceSunken` | Zemin katmanları | `appBg / cardBg / entryBg`, isDark ile uyumlu |
| `scrim` | Modal arka plan | `onSurface @ 0.4`, blur ≤8 |

**NE — tema bazlı önerilen düzeltmeler**

| Tema | Mevcut sorun | Önerilen hedef |
|---|---|---|
| Blossom | `highlight #E85D88` metinde 2.67–3.15:1 | Metin/ikon için mevcut `navigationIcon #A32A60` kullanılmalı (≈6:1). `#E85D88` yalnızca dolgu ve dekorasyon. |
| Glass | `#946B31` metin 4.23:1, `#B88A45` sınır 2.76:1 | Metin `#6E4E1F`, sınır `#8A6229` |
| Light | `navBorder` 1.55:1, switch track 1.04:1 | `controlBorder = #0A0814 @ .28` |
| Midnight / Dim / Sage | `navBorder` 1.8:1 | `controlBorder = #FFFFFF @ .30` (koyu temalarda) |
| Tümü | `onPrimaryContainer` 4.37:1 | `danger.shade900` / `accent.shade900` türetimi |

**NEREDE**
- `lib/core/constants/theme_tokens.dart:553-819` — 6 tema tanımı
- `lib/core/constants/theme_extras.dart:79-257,295-454,516-531` — extras / control / year token'ları
- `lib/core/constants/theme_accents.dart:12-119` — vurgu ve `accessibleAccentFill`
- `lib/core/constants/semantic_colors.dart:1-22` — semantik renkler
- `lib/presentation/screens/settings/settings_components.dart:211-224` — Switch track
- `lib/presentation/widgets/memoria_toast.dart:311-326` — toast semantiği
- `lib/presentation/widgets/day_card_header_navigation.dart:164,216-221` — ikon rengi

**NASIL**
1. `ThemeTokens` içine yeni alanlar ekle: `accentOnFilled`, `accentOnSurface`, `controlBorder`, `focusRing`, `accentFill`.
2. `ThemeExtras` ve `theme_accents.dart` içindeki yinelenen map'leri sil; hepsi `ThemeTokens`'tan okusun.
3. `SemanticColors.for(bool isDark)` tek fabrika olsun; `semantic_colors.dart` içindeki tema adı karşılaştırmalarını kaldır.
4. `if (t.id == 'blossom')` bloklarını `t.accentOnFilled` / `t.sendFill` alanlarına çevir (12 dosya).
5. CI: `tools/check_contrast.dart` ekle — 6 tema × {appBg, cardBg, cardBgFocus, entryBg, entryText} için rol bazlı kontrast testi. Eşik: metin 4.5, kontrol 3.

**Kabul kriteri:** Hiçbir temada `highlight` doğrudan `Text(color:)` içinde görünmez; CI kontrast testi yeşil; `grep -r "id == 'blossom'" lib/presentation` sıfır sonuç.

---

### 1.2 Tipografi Ölçeği

**NE — `AppType` token tablosu** (`lib/core/constants/app_type.dart` — yeni dosya)

| Token | Boyut | Weight | Height | Tracking | Kullanım |
|---|---:|---|---:|---:|---|
| `display` | 26 | 600 | 1.15 | −0.01 | Gün tarihi (kart başlığı) |
| `title` | 20 | 700 | 1.25 | −0.01 | Modal başlığı, marka |
| `heading` | 17 | 600 | 1.3 | 0 | Island başlığı |
| `body` | 15 | 400 | 1.5 | 0 | Not metni, açıklama |
| `label` | 13 | 600 | 1.35 | 0.01 | Buton, satır başlığı |
| `caption` | 11 | 500 | 1.4 | 0.02 | Zaman, sayı, alt bilgi |
| `overline` | 10 | 700 | 1.4 | 0.12 | Tüm büyük etiketler |

Kurallar:
- **8px ve 9px yasak.** En küçük değer 10, tercihen 11.
- Kesirli boyut yok (10.5, 11.5, 12.5, 13.5, 14.5 kaldırılır).
- `TextScaler` asla `.clamp(max: 1.8)` ile sınırlandırılmaz; minimum 1.0.
- Aynı kavram tek isim: **anı / memory**. `note`, `entry`, `record` kaldırılır.
- Emoji arayüzde kullanılmaz; yalnızca kullanıcı notu içinde.

**NEREDE**
- `lib/core/constants/app_type.dart` (yeni)
- `lib/core/constants/theme_tokens.dart:288-304` — TextTheme tanımı
- `lib/core/constants/memoria_geometry.dart:128,136` — 9px/8px sabitleri
- `lib/presentation/screens/crash_screen.dart:85-86` ve `legacy_migration_screen.dart:407-408` — scaler clamp
- `lib/presentation/widgets/deck_widgets.dart:487-488`, `day_swipe_hint.dart:173-183` — softWrap
- 7× `lib/core/i18n/app_strings/*.dart` — emoji ve "dice" metinleri

**NASIL**
1. `AppType.of(context)` statik erişim: `AppType.of(context).body.copyWith(color: t.entryText)`.
2. Tüm `fontSize:` literal'larini token'a çevir; CI'da `fontSize: [0-9]` araması yasakla (golden helper'lar hariç).
3. `softWrap:false` olan yerlere `softWrap:true, maxLines:2, overflow: ellipsis`.
4. `tr.dart:187-191` ve diğer 6 dildeki "zar/dice" metinlerini "rastgele anı" diline çevir.
5. `app_strings.dart:134-143` deprecated `dicePrompts` getter'ını sil, katalog sayısını güncelle.

**Kabul kriteri:** `grep -rE "fontSize: (8|9|10\.5|11\.5|12\.5|13\.5|14\.5)" lib` sıfır; 7 dilde emoji ikon yok; %200 text scaling testi geçiyor.

---

### 1.3 Boşluk, Radius, Elevation, Motion

**NE**

| Sistem | Token | Değer |
|---|---|---|
| Boşluk | `spaceXs / Sm / Md / Lg / Xl` | 4 / 8 / 16 / 24 / 32 |
| Radius | `radiusCard / radiusControl / radiusChip` | 28 / 20 / 12 |
| Elevation | `shadowAmbient / shadowFocus / shadowOverlay` | blur 12 off 4 · blur 24 off 10 · blur 32 off 12 |
| Motion | `quick / standard / deliberate` | 120ms / 220ms / 400ms, tek `easeOutCubic` |
| Haptic | `tap / commit / destructive / nav` | light / medium / heavy / selection |

**NEREDE**
- `lib/core/constants/design_tokens.dart` — `MemoriaSpacing`, `MemoriaRadius`, `MemoriaElevation`, `MemoriaMotion` (tek kaynak)
- `lib/core/constants/memoria_geometry.dart` — eski sabitler bu ailelerin alias'ı
- `lib/presentation/modals/app_dialog.dart` — overlay gölgesi
- `lib/presentation/widgets/day_card.dart` — kart gölgesi (raised / focused)
- `lib/presentation/screens/home_deck.dart` ve `.../home/home_deck_motion.dart` — haptic/motion çağrıları

**NASIL**
1. `MemoriaGeometry` içine boşluk/radius/shadow/motion alanları ekle; mevcut 3/6/7/9/14/18 değerlerini bunlara eşle. → `design_tokens.dart` tek kaynak, `MemoriaGeometry` alias.
2. 23 `BorderRadius.circular(...)` kullanımını 3 token'a indir. → kart/modal/kontrol ve sık kullanılan 12px radius token'a bağlandı; kalan özel illüstrasyon radius'leri alan sabitidir.
3. `BackdropFilter` yalnızca `t.hasGradient` (glass) yolunda kalsın; opak fill arkasındaki blur'ları sil.
4. 13 süreyi 3'e indir; FAB overshoot hariç tüm curve'ler `easeOutCubic`. → `smoothOutCurve = MemoriaMotion.curve`; geçişler 120/220/400ms, debounce/pulse gibi iş süreleri ailenin dışında.
5. `MemoriaFeedback.kind(FeedbackKind)` tek API; tüm `light()/selection()` çağrılarını buna bağla.

**Kabul kriteri:** Golden'da iki kart üst üste bindiğinde aynı gölge; `reduceMotion` açıkken hiçbir one-off animasyon kalmasın.

---

### 1.4 İkon Sistemi ve Marka

**NE**
- Tek ikon ailesi: Flutter Material ikonları (`Icons.*_rounded`) — 20px normal, 24px başlık. Özel Material Symbols fontu (5 glyph) kaldırıldı.
- `FeatherIcon` elle çizimi silinir; altın tüy+sinir ağı `assets/branding/memoria-launch.png` tek marka olarak vektör/SVG'ye aktarılır.
- Emoji ikonları ikonlarla değiştirilir: ✅→`check_rounded`, 🚀→`arrow_forward_rounded`, ✏️→`edit_rounded`, 🕰️→`history_rounded`, 🕊️→`favorite_border_rounded`, ✦→`auto_awesome_rounded`.
- Ürün adı her yerde **Memoria**; "POWERED by HİLMİ" kaldırılır; PDF author "Memoria".
- iOS launch: gerçek @1x/@2x/@3x varlık, arka plan `#18181D`, boş 68-byte dosya silinir.
- Android: `ic_launcher_foreground` şeffaf, ayrı background, `ic_launcher_round` gerçek yuvarlak; splash API 31+ için ayrı vektör ikon.

**NEREDE**
- `lib/presentation/widgets/day_card_header_navigation.dart`, `lib/presentation/widgets/composer_bar.dart`, `lib/presentation/screens/home/home_deck_view.dart`
- `lib/presentation/widgets/feather_icon.dart` (silindi)
- `ios/Runner/Assets.xcassets/LaunchImage.imageset/*`, `ios/Runner/Base.lproj/LaunchScreen.storyboard`
- `android/app/src/main/res/mipmap-*`, `values-v31/styles.xml`
- `lib/presentation/screens/settings_screen.dart:492-509`, `lib/core/constants/app_constants.dart:6`

**NASIL**
1. `NavigationSymbols.*` çağrıları `Icons.*_rounded` ile değiştirildi; özel font dosyası, pubspec kaydı ve golden font yükleyicisi kaldırıldı. `ui_icon_gate_test` geri dönüşü engelliyor.
2. Marka SVG'sini `assets/branding/memoria-mark.svg` olarak ekle; splash/launcher/onboarding aynı dosyadan üretilsin.
3. `grep -rE "😀|✅|🚀|✨|✏️|🕰️|🕊️|✦" lib/core/i18n lib/presentation` sıfır olana kadar temizle.

**Kabul kriteri:** Uygulamanın her ekranında tek marka, tek ikon ailesi, tek ürün adı; iOS ilk karesi boş beyaz değil.

---

## 2. Ekran Şartnameleri

Aşağıdaki her ekran için **hedef yerleşim** üç kırılımda verilir:
- **M** = 360×780 telefon
- **T** = 840×1024 tablet (iki panel)
- **D** = 1440×900 masaüstü (üç panel)

### 2.1 Başlatma / Shell

**NE**
- Splash arka planı varsayılan tema yüzeyi; marka 64px, 400ms fade-in; altında 12px "Memoria".
- Yükleme göstergesi: 40px nabız atan marka (stock CircularProgressIndicator yok).
- Shell tema ve dil ilk frame'den önce okunur; beyaz/koyu flaş yok.
- Status bar ikonları tema ile uyumlu (`AnnotatedRegion`).

**NEREDE**
- `lib/main.dart:35-85,252-297`, `lib/app/app.dart:203-218`
- `ios/Runner/Base.lproj/LaunchScreen.storyboard`
- `android/app/src/main/res/values{,-night}/styles.xml`

**NASIL**
1. `_prepare()` içinde `prefTheme` ve `prefLanguage` oku, `_StartupData`'ya ekle.
2. `_shell()` `AppThemes.byId(data.themeId).toThemeData()` kullan; `AppStrings(data.language).retry`.
3. Her shell'i `AnnotatedRegion<SystemUiOverlayStyle>` ile sar.
4. Android `windowLightStatusBar=false`, `windowSplashScreenBackground=#18181D`.

**Kabul:** Açık tema kullanıcı koyu flaş görmüyor; İngilizce kullanıcı Türkçe buton görmüyor.

---

### 2.2 Onboarding

**NE — 3 ekran, 3 adım, 4 dp düğme değil**
- Ekran 1: Tek cümle + gerçek ölçekli gün kartı önizlemesi (min 12px yazı).
- Ekran 2: Kaydırma öğretimi — **tek 20px chevron + tek 12px caption**. El animasyonu, dört balon, 2.6sn nabız yok.
- Ekran 3: "İlk anını yaz" — metin doldurulur **ve klavye açılır**, tek dokunma.
- Sayfa göstergesi: görünür 8px nokta, 44px hit area, 8px aralık.
- İlham çipleri: `Wrap(spacing:8, runSpacing:8)`, her çip 44px yüksek.
- Panel genişliği 420, gölge blur ≤24 offset ≤8.

**NEREDE**
- `lib/presentation/modals/onboarding_modal.dart:107,170-172,191-197,489-561`
- `lib/presentation/modals/onboarding/onboarding_story_graphics.dart:44-158`
- `lib/presentation/modals/onboarding_graphics.dart:42-43`
- `lib/presentation/widgets/swipe_nudge_overlay.dart:97-166`
- `lib/presentation/screens/home/home_deck_dialogs.dart:193-203`
- `lib/presentation/widgets/composer_bar.dart:114-120,437`

**NASIL**
1. `SwipeNudgeOverlay` bileşenini 20px `Icons.keyboard_arrow_left` + tek `Text` ile değiştir.
2. `onboarding_modal.dart` within `Wrap` yap; `childAspectRatio` kaldır.
3. CTA: `onResult` sonrası `WidgetsBinding.instance.addPostFrameCallback((_) => _composerFocus.requestFocus())`.
4. `_guideWillPlay` autoFocus engelini kaldır; odak tek seferlik restore ile çakışmasın.

**Kabul:** İlk açılışta üst üste binen çip yok; CTA tek dokunmayla klavyeyi açıyor.

---

### 2.3 Ana Ekran

**NE — düzen matrisi**

| Kırılım | Yerleşim |
|---|---|
| M (<840) | Tek kolon: üst başlık (44dp ikonlar) → gün kartı (max 380, dikey ortalanmış) → composer dock (sabit alt) |
| T (840–1439) | Sol takvim 360 + kart 480 (Expanded) · üst çubuk görünür |
| D (≥1440) | Sol takvim 360 + kart 480 + sağ anı paneli 320 · üst çubuk + Focus Mode |

Kart genişliği **asla 480px'i aşmaz**; not satırı ~60 karakter. `hideRestingPreviews` kaldırılır; ghost gün önizlemeleri her kırılımda görünür (dar ekranda 32px altına inerse gizlenir).

**NE — üst çubuk (T/D)**
- Sol: tüy marka 28px + "Memoria" 20/600 + "JOURNAL & NOTE" 10/700 tracking .12.
- Orta: Ayarlar / Takvim / Arama / Özet — dört 48dp ikon, `t.navigationIcon`, 8px aralık; grup başlığı ay/yıl 13px.
- Sağ: "Odak Modu" 12px + 48×28 pill switch.
- Focus açık: sol ve sağ panel `AnimatedSize(220ms)` ile kapanır, kart **tek kolonda ortalanır**, üst çubuk görünür kalır.

**NE — sağ panel Doğru davranış**
Başlık "Bu günün anıları" (veya gerçek rastgele seçim), altında seçili günün tarihi + `notesCount`, en fazla 3 not önizlemesi, buton etiketi **"Başka bir anı göster"** (başlıkla aynı değil).

**NEREDE**
- `lib/presentation/screens/home/home_deck_view.dart:62-70,113-160,303-345,508-540,756-808,1051`
- `lib/presentation/utils/home_deck_layout.dart:12-16`
- `lib/presentation/screens/home_deck.dart:801-850`

**NASIL**
1. `wideDeckMaxWidth = 480`, `threePaneMaxWidth = 1560`, `memoryPaneWidth = 320`.
2. `hideRestingPreviews: false`; ghostWidth `if (gutter < 32) 0 else min(gutter, 96)`.
3. Üst çubuk ikonlarını `t.navigationIcon ?? t.foreground` yap (mobil ile aynı).
4. Sağ panel başlığını `strings.today`-türevi veya yeni `recentMemories` anahtarı yap; butonu `_handleRandomMemory` + etiket "Başka bir anı".
5. `journal.message` satırını sil, tüm mesajları `MemoriaToastHost`'a taşı.

**Kabul:** 320px'de ghost leke yok; 1440px'de üç panel sıralı; Focus açıkken yalnızca kart; aynı buton mobil/desktop aynı renk.

---

### 2.4 Gün Kartı ve Not Girdileri

**NE**
- Kart: 380px mobil / 480px geniş, radius 28, `shadowFocus`, 1px `cardBorder`.
- Not kutucuğu: padding 12/10, radius 20, sol 3px renk rayı (`entry_accents.dart` 5 renk → temaya uyarlanmış 5 ton).
- Zaman 11px caption, metin 15px/1.5 body, seçili animasyon 220ms.
- Boş durum: 40px tüy + tek cümle + birincil "İlk notu yaz" butonu; 88px ikon tapınağı yok.
- Nudge sırasında notlar **görünür ve dokunulabilir** kalır.

**NEREDE**
- `lib/presentation/widgets/day_card.dart:276-286`, `day_card_components.dart:93-119`, `day_entry_tile.dart:99-122,270-286`
- `lib/core/constants/entry_accents.dart:30-51`

**NASIL**
1. `Opacity(0)+IgnorePointer` kaldır; yerine overlay ok.
2. `BorderRadius.circular(18)` → `radiusControl(20)`, `EdgeInsets.fromLTRB(14,8,14,8)` → 12/10.
3. `entry_accents.dart` sabit 5 rengi `ThemeTokens` üzerinden türet (blossom'da altın/blue zıtlığı azalt).
4. `SelectableText` pointer-down dışlamasını kaldır; uzun basma ile seçim, sürükleme ile kaydırma.

**Kabul:** 5 renk her temada okunabilir; metinde başlayan dikey sürükleme yıl değiştiriyor.

---

### 2.5 Composer

**NE**
- Üç kontrol: dice (48), metin alanı (Expanded, min 45), ekle (48), gönder (48).
- Gönder **pasifken** `accent @ .18` dolgu + `accentOnSurface` ikon; aktifken tam dolgu. Üç kontrol eşit görünmesin.
- Fotoğraf temizleme tooltip'i **"Fotoğrafı kaldır"**.
- Düzenleme şeridi inset token'lardan türetilir (`composerHorizontalPadding + composerControl + gap`).
- Mesaj composer altına değil toast host'a gider.

**NEREDE**
- `lib/presentation/widgets/composer_bar.dart:202-204,230-238,312,356-367,429-443,531-541,578-602`
- `lib/presentation/screens/home/home_deck_view.dart:439-449`

**NASIL**
1. `_SendButton` için `idleSurface`/`activeSurface` token'ları ekle.
2. Yeni `removePhoto` anahtarı 7 dile ekle; `deleteEntry` kullanımını kaldır.
3. `68` → `MemoriaGeometry.composerHorizontalPadding + composerControl + composerAttachmentGap`.

**Kabul:** Gönder butonu pasifken bile birincil olduğu belli; yanlış tooltip yok.

---

### 2.6 Takvim

**NE**
- Gün hücresi **44×44**, aralık 8, 7 kolon; year picker da 44.
- Gelecek gün: kesikli kenar + 11px sayı; bugün: dolu vurgu + `accentOnFilled`; hafta sonu: küçük nokta; seçili: 2px focus ring.
- Ay kısaltması `DateLabels.monthAbbrev` (grapheme-safe).
- Alt eylemler 44dp, 13px, PDF ikonlu tooltip.
- Yıl seçici ±12 değil, kaydırmalı liste veya direkt yıl girişi.
- Gömülü takvimde takvim ikonu no-op değil; ilgili güne kaydır + highlight.

**NEREDE**
- `lib/presentation/modals/calendar/calendar_grid.dart:129-134,238-283,330-334,349,391-425,443-448`
- `lib/presentation/modals/calendar_modal.dart:286-289,331`
- `lib/presentation/modals/calendar/calendar_chrome.dart:230,259-268,332`
- `lib/presentation/screens/home/home_deck_dialogs.dart:28-36`

**NASIL**
1. `mainAxisExtent: 44`, `crossAxisSpacing: 8`.
2. `name.substring(0,3)` → `DateLabels.monthAbbrev`.
3. `Scrollable.ensureVisible` sonrası 220ms vurgu animasyonu.
4. Yıl seçiciyi `ListWheelScrollView` veya `TextField` yap.

**Kabul:** Parite testi RenderBox ölçsün (beyana değil); 44dp gerçek.

---

### 2.7 Arama

**NE**
- Kapatma ikonu `MemoriaCloseButton` (18px) — tüm modallarda aynı.
- Sonuçlar scroll pagination (60 değil, ekran sonuna gelince yükle); `searchLoading` gerçek skeleton gösterir.
- Sonuç satırı 44dp, `label` 13px, tarih `caption` 11px.

**NEREDE**
- `lib/presentation/modals/search_modal.dart:67,223,252-261,384-402,416`

**NASIL**
1. "Daha fazla" butonunu kaldır; `NotificationListener<ScrollNotification>` ile sayfa yükle.
2. `searchLoading` için 3 shimmer satır.

**Kabul:** Uzun defterde tek kaydırmayla devam; kapatma ikonu aynı.

---

### 2.8 Zaman Tüneli

**NE**
- Başlıkta ay oku: `‹ Ekim 2026 ›` — karşılaştırma tek ekranda.
- Reklam yalnızca **aylık özet tamamlandıktan sonra**; gün grupları arasında reklam yok.
- Boş durum: `ConstrainedBox(minHeight:120, maxHeight:200)`, tek cümle + "İlk notu yaz".
- Kapatma `MemoriaCloseButton`.

**NEREDE**
- `lib/presentation/modals/timeline_modal.dart:94-97,122-155,279-284,295-328,341-354,441-459,513-520`
- `lib/presentation/screens/home/home_deck_dialogs.dart:55-58`

**NASIL**
1. Başlığa `Row(prev, Text(month), next)` ekle, `JournalDateSelected` tetikle.
2. Reklam bloklarını kaldır; `onMonthSummaryComplete` callback'i ekle.
3. `fontWeight` + `fontVariation` çakışmasını tek mekanizmaya indir.

**Kabul:** Ay değiştirmek için kapat↔takvim gerekmiyor.

---

### 2.9 Ayarlar

**NE — yapı**
- Ayarlar **tam sayfa route** (dialog üstüne dialog yok): `Navigator.push(SettingsScreen())`.
- Dört island: Görünüm / Duyusal / Güvenlik + Yedekleme / Hakkında.
- Güvenlik island'ı her zaman görünür (PIN kaldır/değiştir, kilit süresi); "daha fazla seçenek" arkasında değil.
- Her satır 48dp, 16dp yatay inset, tek ayırıcı (içerik varsa).
- Mesaj alanı: `liveRegion:true`, 5 sn, `MemoriaToast` ile aynı bileşen.
- Satın alma: ürün kartı — ad, fiyat, 3 fayda, dolu "Satın al", ikincil "7 gün reklamla".
- Dil: bayrak yok, yerel dil adı ("Deutsch", "日本語").
- Safe Mode metni gerçek listeyi anlatıyor.

**NEREDE**
- `lib/presentation/screens/settings_screen.dart:171-178,216-254,268-297,331-341,480-509`
- `lib/presentation/screens/settings/settings_security_view.dart:85-109,168-285`
- `lib/presentation/screens/settings/settings_components.dart:195-224`
- `lib/presentation/screens/settings/settings_purchase.dart:73-79,109-167`
- `lib/presentation/screens/settings/settings_appearance_view.dart:192-209`
- `lib/presentation/screens/settings/settings_dialogs.dart:55,166,215-219`

**NASIL**
1. Switch satırı: `InkWell.onTap: null`, `Switch(onChanged: onChanged)` — çift tetikleme bitir.
2. Butonlar arası 12dp.
3. `iap_restore` tek giriş; ikincil bağlantı farklı key.
4. `SettingsOptionsDialog` satırlarına `minHeight:48`.
5. Safe Mode metnini `safeModeKeys` ile eşleştir.

**Kabul:** Switch tek dokunmada değişiyor; dialog üstünde dialog yok; satın alma kartında fiyat var.

---

### 2.10 PIN / Kilit / Biyometri

**NE**
- Kilit ekranı: 4–8 hane otomatik gönder; ayrı Unlock butonu yok.
- "PIN'i unuttum" bağlantısı → cihaz biyometrisi/PIN ile sıfırlama veya yedekten geri yükleme.
- Biyometrik gerekçe cümle: "Özel defterini açmak için yüzünü kullan."
- Biyometri kayıtlı değilse tuş **gizlenir** veya "Biyometri ayarla" yönlendirmesi gösterilir.
- PIN değiştirme: mevcut PIN doğrula → yeni PIN → onay (3 adım); kaldırma: mevcut PIN → onay (2 adım).
- Yanlış PIN mesajı `liveRegion`, 5 sn; standart 5 deneme/30 sn kilit korunur.

**NEREDE**
- `lib/presentation/widgets/lock_screen.dart:69-74,100-301,352-359,417`
- `lib/presentation/blocs/lock/lock_bloc.dart:199-219`
- `lib/presentation/screens/settings/settings_security_view.dart:209-263`
- `lib/data/repositories/security_repository_impl.dart:210`

**NASIL**
1. `if (pin.length >= 4) add(LockPinSubmitted(pin))` — Unlock butonunu kaldır.
2. Yeni `forgotPin` akışı + `biometricReason` anahtarları 7 dile ekle.
3. `isBiometricAvailable()` kullan; `isDeviceSupported()` kullanma.
4. `'☺'` label'ını açık semantic ile değiştir.

**Kabul:** Unutulan PIN kilit değil; biyometrik tuş ölü değil.

---

### 2.11 Rastgele Anı

**NE**
- Tek akış: tüm günleri yükle → son seçilen id hariç havuz → seç → tarihe git + 7sn vurgu.
- Aynı akış masaüstü sağ panelden de tetiklenir; panel gerçek rastgele girdiyi gösterir.
- Karışıklık: metin varsa "Önce notu kaydet" açıkça söylenir; **sadece pending image** değil.

**NEREDE**
- `lib/presentation/screens/home_deck.dart:801-850`
- `lib/presentation/screens/home/home_deck_view.dart:756-808`
- `lib/presentation/screens/home/home_deck_dialogs.dart:4-5,37-40`

**NASIL**
1. `_memoryPanePick` state'i; panel butonu "Başka bir anı göster".
2. `_guardNavigation()` tek helper, tüm giriş noktaları aynı mesajı gösterir.

**Kabul:** Panel başlığı ile içerik birbirini doğruluyor.

---

### 2.12 Yedekleme / Geri Yükleme

**NE**
- Üç eylem net: **Şifreli yedek (önerilen)** — dolu FilledButton + kilit ikonu; **Düz JSON (gelişmiş)** — TextButton; **Geri yükle** — OutlinedButton + yukarı ok.
- Başarı ekranı kapanmaz; kalıcı kart: dosya adı, boyut, konum, **Klasörü aç** / **Paylaş**, `Semantics(liveRegion:true)`.
- Hata: insan dilinde mesaj + "Tekrar dene" + "Yedek almayı bilmiyorum" yardımı.
- Restore: şifreli/düz ayrımı, parola alanı, ilerleme, iptal.

**NEREDE**
- `lib/presentation/modals/backup_modal.dart:41-59,247-264,694-698,737-851`
- `lib/core/i18n/backup_strings.dart:152-160,491-520`
- `lib/presentation/screens/settings_screen.dart:171-178,239-252`

**NASIL**
1. `backup.actionLabel` yerine üç ayrı anahtar; `sub` için `maxLines:2`.
2. `ImportSummary`/sonuç modeliyle kalıcı sonuç kartı.
3. Her butona `Semantics(button:true,label:...)`.

**Kabul:** Kullanıcı hangi yedeğin güvenli olduğunu ilk bakışta biliyor.

---

### 2.13 Legacy Migrasyon

**NE**
- Yeni kullanıcı: migrasyon ekranı **hiç gösterilmez**; `hasLegacyData()==false` ise flag yazılır, onboarding'e geçilir.
- Gerçek veri varsa: dürüst metin — "Eski defterin aktarılıyor (1/2)… Geçen süre 00:42", **İptal** butonu, 90sn yerine 15sn packet timeout + retry.
- Başarısızlık: insan mesajı + `migrationReadError(code)` + "Yedeği içe aktar" + "Destek" (gerçek bağlantı).
- "Uygulamaya geç": ya kalıcı `prefMigrationSkipped` yazar ya da metin "Bu oturum için geç" der.
- PIN çakışması: görünür uyarı + kullanıcı seçimi.
- Dil: ilk frame'de sistem dili/prefLanguage kullanılır, Türkçe varsayılan değil.
- Back: `PopScope` + "Aktarım sürüyor, çıkmak istiyor musun?".

**NEREDE**
- `lib/main.dart:162-165,317-320`
- `lib/presentation/screens/legacy_migration_screen.dart:82,118-124,150-217,254-260,382-389,414-465,699-711,726-775`
- `lib/data/migration/legacy_web_export.dart:127-133`
- `lib/data/migration/legacy_migration_service.dart:302-325,348-351`

**NASIL**
1. `_prepare()` içinde `decryptor.hasLegacyWebViewData()` sonucuna göre `needsMigration` hesapla.
2. Progress state'i: `originsDone`, `elapsed`, `cancel`.
3. `LEGACY_*` kodlarını `AppStrings.migrationReadError(code)` ile eşle; panoya insan metni kopyala.
4. `prefMigrationSkipped` ekle, `safeModeKeys`'e dahil etme (kalıcı ret).

**Kabul:** "Bir an sürecek" yalanı yok; her açılışta tekrar çıkış yok; Back yarım aktarım bırakmıyor.

---

### 2.14 Çöküş / Hata / Depolama Uyarısı

**NE**
- Kullanıcıya tek insan cümlesi + "Tanılamayı kopyala" (tek eylem).
- Stack trace yalnızca `kDebugMode` içinde ayrı sayfa; üretimde yok.
- Tanılama çıktısı: başlık + anahtar/değer satırları + son 20 `AppLogger` kaydı (zaten var); ham `StateError: ...` yok.
- Depolama uyarısı: Retry + **Yedekten geri yükle** + kurtarma kopyası (açıklamalı).
- Tema: çöküş ekranı kullanıcının temasını kullanır.

**NEREDE**
- `lib/presentation/screens/crash_screen.dart:78,85-86,182-299`
- `lib/core/error/global_error_handler.dart:55-63`
- `lib/presentation/widgets/storage_error_notice.dart:91-120`
- `lib/presentation/screens/legacy_migration_screen.dart:393`

**NASIL**
1. `if (kDebugMode) rawStack else humanMessage`.
2. ExpansionTile başlığı ile butonu tek eyleme birleştir.
3. `AppThemes.byId(prefTheme)` tüm hata ekranlarına uygula.
4. Storage notice'a `onRestore` callback ekle.

**Kabul:** Üretim derlemesinde stack trace görünmüyor; tek kopyalama eylemi var.

---

### 2.15 Reklam Yüzeyleri

**NE**
- Tam kart reklam **ilk yatay kaydırmayı asla engellemez**; yalnızca tamamlanmış aylık özetten sonra gösterilir.
- Kapatma 16dp inset + `MemoriaCloseButton`; `PopScope` ile Back kapatır.
- Zaman tünelinde gün grupları arasında reklam yok.
- Üstü "Sponsored" düz etiket; "Thank you for supporting Memoria" duygusal metin kaldırılır.
- Native ad factory renkleri temadan, kapatma metni localization'dan.

**NEREDE**
- `lib/domain/services/full_card_ad_flow.dart:162-171,301-348`
- `lib/domain/services/full_card_ad_cadence.dart:151-152`
- `lib/presentation/widgets/full_card_native_ad.dart:224-288`
- `lib/presentation/modals/timeline_modal.dart:341-354`
- `android/app/src/main/kotlin/.../MemoriaNativeAdFactory.kt:34-40,70-107`

**NASIL**
1. `beforeNavigate` kaldır; cadence `onMonthSummaryComplete`'e bağla.
2. `PopScope(canPop:false, onPopInvoked: (_) => closeAd())`.
3. `Icons.close` → `MemoriaCloseButton`.

**Kabul:** İlk kaydırma her zaman tarih değiştirir; Back reklamı kapatır.

---

## 3. Durum ve Geri Bildirim Şartnamesi

### 3.1 Durum makinesi

| Durum | Görünüm | Süre | Erişilebilirlik |
|---|---|---|---|
| `loading` | 3 shimmer not satırı + "Anıların yükleniyor…" | Veri gelene kadar | `liveRegion` |
| `empty` | 40px marka + tek cümle + "İlk notu yaz" | Kalıcı | `button` |
| `error` | İnsan mesajı + Tekrar dene + Geri yükle | Kalıcı | `alert` |
| `success` | Tek toast, 5 sn, gerekirse undo | 5 sn | `liveRegion` |
| `save` | Haptic `commit` + checkmark 220ms (tüm temalarda) | Anlık | `liveRegion` |

**NEREDE:** `lib/presentation/screens/home/home_deck_view.dart:46-51,439-449`, `lib/presentation/widgets/memoria_toast.dart`, `lib/presentation/widgets/day_card.dart:280-286`, `lib/presentation/blocs/journal/journal_bloc.dart:84-90`.

### 3.2 Bildirim hiyerarşisi
- **Toast** → geçici başarı/hata, tek host, bottom+92, 16dp inset.
- **Inline banner** → yalnızca kalıcı engel (depolama hatası), üstte.
- **Dialog** → yalnızca karar isteyen durum.
- `ScaffoldMessenger` tümden kaldırılır; `MemoriaToastHost` tek kanal.

### 3.3 Back navigasyonu (Android)

| Ekran | Back davranışı |
|---|---|
| Ana ekran | Çıkış onayı (ilk kez "Çıkmak için tekrar bas") |
| Kilit | Back yoksayılır, `PopScope(canPop:false)` |
| Migrasyon | "Aktarım sürüyor, çıkmak istiyor musun?" |
| Tam kart reklam | Reklamı kapatır |
| Dialog | Üst dialogu kapatır |
| Ayarlar | Önce alt akış, sonra sayfa |

**NEREDE:** `lib/app/app.dart:282-302`, tüm ekranlar; `AndroidManifest.xml` `enableOnBackInvokedCallback=true`.

### 3.4 İzin akışları

| İzin | Ön açıklama | Red sonrası |
|---|---|---|
| Bildirim | "Günlük hatırlatıcı için izin gerekiyor" (kaydettikten sonra değil, ayarlardan) | "Ayarlarda aç" butonu |
| Fotoğraf | Galeri seçimi öncesi kısa metin | "Fotoğraf izni ayarlarda" |
| UMP | "Reklam tercihini soracağız" kartı | Varsayılan: reklam yok, tema ödülü devre dışı |

**NEREDE:** `lib/domain/services/journal_reminders.dart:73-88`, `MemoriaServices.kt:43-47`, `main.dart:243-248`, `ad_consent_controller.dart:27-29`.

---

## 4. Ölçülebilir Kabul Kriterleri

| Kapı | Test | Eşik |
|---|---|---|
| Kontrast | 6 tema × 6 yüzey × 4 rol | metin ≥4.5, kontrol ≥3 |
| Dokunma alanı | RenderBox ölçümü, tüm butonlar | ≥48×48, aralık ≥8 |
| Tipografi | `grep fontSize literal` | 8/9/10.5/11.5/12.5/13.5/14.5 = 0 |
| Emoji | `grep` i18n + presentation | arayüz emoji = 0 |
| Marka | `grep` ürün adı | tek "Memoria" |
| Dil | 7 dil × tüm anahtarlar | parity + BLoC mesajları güncel |
| Back | Her ekran PopScope testi | Back uygulamayı kapatmıyor |
| Loading | Soğuk açılış golden'ı | skeleton görünüyor, boş defter yok |
| Migrasyon | İki açılış testi | migrasyon ikinci açılışta tekrar etmiyor |
| Reklam | İlk swipe testi | tarih değişiyor |
| Golden | 6 tema × 4 tam ekran | gerçek font + ikon, Ahem yok |

**NEREDE:** `test/unit/`, `test/widget/`, `test/golden/`, `.github/workflows/quality-gates.yml`, yeni `tools/check_contrast.dart`, `tools/check_touch_targets.dart`.

---

## 5. Fazlı Yol Haritası

### P0 — Güven ve çekirdek jest (1–2 hafta)
1. `PopScope` + predictive back (A1/A2).
2. `beforeNavigate` kaldır, ilk kaydırma kutsal (U1/A8).
3. `Switch` çift tetikleme + takvim 44dp + onboarding çip taşması (B1/B2/B4).
4. Loading/skeleton + dil olayları (U2/U3).
5. Ham stack trace ve `LEGACY_*` panosu (P10/A13).

**Bittiğinde:** Uygulama "çalışıyor ve beni dinliyor" hissi veriyor.

### P1 — Tasarım vakfı (1 hafta)
1. `ThemePalette` tek kaynak + kontrast CI (R1–R9).
2. `AppType` + 4/8 grid + 3 radius + 3 elevation + 3 motion (T1–T17, L1–L10).
3. Tek ikon ailesi + emoji temizliği + marka tekliği (T4/T5, P1/P13).

**Bittiğinde:** Ekranlar aynı dilde konuşuyor.

### P2 — Akışlar (1–2 hafta)
1. PIN kurtarma + biyometrik gerekçe (U10/A3/A4).
2. Migrasyon: yeni kullanıcı atlama, tek sefer, dürüst progress (U8/U9/A14–A19).
3. Yedekleme ürün kartı + kalıcı sonuç (U7/P21).
4. Ayarlar tam sayfa, dialog yığını yok (U14).

**Bittiğinde:** Kritik akışlarda tıklama sayısı ve belirsizlik yarıya iniyor.

### P3 — Platform (1 hafta)
1. iOS gerçek launch varlığı, splash, bundle/signing dokümanı (P2/A10).
2. Android adaptive icon, splash, per-app locale (A7/A10/A12).
3. Bildirim kanalları, saat ayarı, izin geri dönüşü (A5/A6/A9).
4. M3 bottom sheet veya tam özel karar (A20).

**Bittiğinde:** App Store ve Play Store incelemesine hazır görünüm.

### P4 — Premium katman (1 hafta)
1. Tam ekran golden'lar, gerçek font harness (P4).
2. Mikro-animasyon koreografisi, haptic sözlüğü (L10/U22).
3. Boş durum/skeleton/erişilebilirlik testleri (§3/§4).
4. Satın alma ürün kartı, fiyat, fayda (P21).

**Bittiğinde:** "Ücretli premium" iddiası görsel olarak doğrulanabilir.

---

## 6. Tek Dosya Değişim Haritası (hızlı referans)

| Dosya | Ne değişmeli |
|---|---|
| `lib/core/constants/theme_tokens.dart` | Rol bazlı yeni alanlar, `id ==` istisnaları kaldırılmalı |
| `lib/core/constants/theme_extras.dart` | Yinelenen map'ler silinmeli |
| `lib/core/constants/semantic_colors.dart` | `for(isDark)` fabrikası |
| `lib/core/constants/app_type.dart` *(yeni)* | 7 kademeli tipografi |
| `lib/core/constants/memoria_geometry.dart` | Boşluk/radius/shadow/motion token'ları |
| `lib/core/constants/navigation_symbols.dart` | Tek ikon ailesi, tüm glyph'ler |
| `lib/core/i18n/app_strings/*.dart` | Emoji/dice kaldır, `focusMode` koru, yeni anahtarlar |
| `lib/main.dart` | Tema/dil ilk frame, migration gating, shell |
| `lib/app/app.dart` | Dil olayı, AnnotatedRegion, back |
| `lib/presentation/screens/home/home_deck_view.dart` | Düzen matrisi, üst çubuk, sağ panel, mesaj kanalı |
| `lib/presentation/screens/home_deck.dart` | Back, reklam, PIN, random, loading |
| `lib/presentation/screens/home/home_deck_motion.dart` | `beforeNavigate` kaldır |
| `lib/presentation/screens/settings/**` | Switch, dialog yığını, satın alma, safe mode |
| `lib/presentation/modals/calendar/**` | 44dp, monthAbbrev, yıl seçici |
| `lib/presentation/modals/search_modal.dart` | Scroll pagination, close button |
| `lib/presentation/modals/timeline_modal.dart` | Ay oku, reklam kaldır |
| `lib/presentation/modals/backup_modal.dart` | Üç eylem, kalıcı sonuç |
| `lib/presentation/modals/onboarding_modal.dart` | Wrap, tek caption, CTA klavye |
| `lib/presentation/widgets/lock_screen.dart` | Otomatik gönder, forgot PIN, biyometri |
| `lib/presentation/widgets/composer_bar.dart` | Gönder hiyerarşisi, tooltip, inset |
| `lib/presentation/screens/crash_screen.dart` | İnsan mesajı, tema, debug stack |
| `lib/presentation/screens/legacy_migration_screen.dart` | Progress, iptal, back, dil, pano |
| `lib/presentation/widgets/full_card_native_ad.dart` | Back kapatma, 16dp inset, close icon |
| `android/**` | Back flag, adaptive icon, splash, izinler, locale |
| `ios/**` | Launch varlığı, storyboard, bundle/signing |
| `.github/workflows/quality-gates.yml` | Kontrast, touch target, back, dil, golden kapıları |

---

## 7. Son Söz

Bu şartname, `DESIGN_AUDIT.md`'teki 174 bulgunun çözüm karşılığıdır. Uygulandığında ortaya çıkacak ürün; tek marka, tek tipografi ölçeği, tek renk rol sistemi, tek geri bildirim kanalı ve her_platformda tutarlı bir davranışa sahip olur.

Mevcut kodun mühendislik kalitesi bu dönüşümü taşıyacak seviyede — 496 test ve %81 kapsam güvenli bir zemin sağlıyor. Eksik olan şey yetenek değil, **ürün kararı ve tasarım disiplini**. P0 ve P1 tamamlandığında uygulama "premium görünmeye" başlar; P2–P4 tamamlandığında "premium olduğunu iddia edebilir".
