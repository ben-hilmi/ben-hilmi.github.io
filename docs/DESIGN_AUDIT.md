# Memoria Flutter — Kıdemli UI / UX / Product Design Denetimi

**Tarih:** 2026-11-27
**Yöntem:** 5 bağımsız uzman katmanı (renk + tipografi, buton + yerleşim, UX akışları, premium karşılaştırma, Android platform konvansiyonları), golden görsellerin incelenmesi, kaynak kod satır doğrulaması.
**Doğrulama:** En yıkıcı iddialar doğrudan kod üzerinde teyit edildi — `Switch` çift tetiklemesi (`settings_components.dart:195-224`), takvim hücresinin 34dp olması (`calendar_grid.dart:131`), `*LanguageChanged` olaylarının hiç `add()` edilmemesi, iOS launch görselinin 68 byte olması, `ic_launcher_round.png` ile `ic_launcher.png`'in aynı SHA-256 değerine sahip olması, kodda `PopScope`/`WillPopScope` bulunmaması.

**Etki düzeyi:** Kritik = kullanıcıyı engeller veya veri/güven kaybettirir · Yüksek = premium algıyı ciddi bozar · Orta = tutarsızlık/kalite kaybı · Düşük = detay kusuru.

**Toplam:** 174 genişletilmiş bulgu (R15 + T17 + B45 + L10 + U36 + P25 + A26). Beş uzmanın ham raporunda 164 madde vardı; birleşik maddeler ayrıldı ve 10 çapraz kesen yerleşim maddesi (L1–L10) eklendi.
**Puanlar:** Renk 42 · Tipografi 38 · Yerleşim 46 · UI 44 · UX 39 · Premium 31 (detaylı gerekçe §8).

---

## 1. Renk Sistemi

### R1 — Kritik · Tema / PIN / Takvim / Toast
- **Sorun:** Blossom `highlight = #E85D88` metin ve ikon rengi olarak kullanılıyor. Ölçülen kontrast: `cardBg #FFF1F8` üzerinde 3.02:1, `cardBgFocus #FCE6F0` üzerinde 2.79:1, `entryBg #FBE0ED` üzerinde 2.67:1, `appBg #FFF8F5` üzerinde 3.15:1. Kaynaklar: `theme_tokens.dart:793`, `home_deck_view.dart:759-762`, `deck_widgets.dart:491`, `settings_appearance_view.dart:187`, `memoria_toast.dart:342`.
- **Neden sorun:** Ücretli Sakura temasının birincil vurgu rengi, kendi yüzeylerinin üçünde WCAG AA'ı (4.5:1) ve hatta non-text eşiğini (3:1) geçemiyor. Bu, "premium" değil "test edilmemiş" sinyali verir.
- **Premium çözüm:** Vurgu rengini yüzeye göre seçen tek bir `accentOnSurface` rolü; kontrast otomatik hesaplanıp yeterli varyant seçilsin.
- **Örnek tasarım yaklaşımı:** Mevcut `ThemeAccents.accessibleAccentFill('blossom')` algoritmasını metin/ikon rollerine de uygula; CI'da 6 tema × 6 yüzey matrisi için `contrast >= 4.5` testi çalıştır.

### R2 — Yüksek · Cam teması / Takvim / Ghost gün
- **Sorun:** Glass `highlight #946B31` metin olarak 4.23:1 / 4.38:1; `accentEdge #B88A45` kontrol sınırı 2.76:1.
- **Neden sorun:** AA'a çok az kalmış metin ve görünmez kontrol kenarı, ücretli "buzlu cam" temasını ucuzlaştırıyor.
- **Premium çözüm:** `accentEdge` için en az 3:1, metin için 4.5:1 hedefleyen ayrı token'lar.
- **Örnek:** Kenarlık için `#8A6229`, metin için `#6E4E1F` türet; hover/active durumlarını opaklıkla değil renkle ayır.

### R3 — Yüksek · Tüm ekranlar
- **Sorun:** `navBorder` ailesi 1.39–1.82:1 (`theme_tokens.dart:592,632,670,710,754,796`). Switch pasif halkası, boş PIN noktası (`lock_screen.dart:179`), ayırıcılar, bottom-sheet tutamacı (`theme_tokens.dart:427`), takvim yıl border'ı (`calendar_grid.dart:457`) bu renge dayanıyor.
- **Neden sorun:** WCAG 1.4.11 kontrol sınırları için 3:1 ister. Kullanıcı dokunabileceği şeyi göremiyor; durum yalnızca görünmez renkle iletiliyor.
- **Premium çözüm:** `controlBorder` rolü, temadan bağımsız en az 3:1.
- **Örnek:** Vurgunun alpha'sını artırmak yerine `onSurface @ 0.25` gibi nötr bir renk kullan; 1px yerine 1.5px sınır ver.

### R4 — Yüksek · Ayarlar
- **Sorun:** Switch pasif track `extras.cardHeaderBorder @ .8` ≈ 1.04:1 (`settings_components.dart:219-222`; `theme_extras.dart:110`). `onboarding_style.dart:50` bunu "1.3–1.9:1 / invisible" diye belgeliyor ama düzeltmiyor.
- **Neden sorun:** Bilinen kusur bilinçli olarak gönderilmiş; kontrolun hiçbir sınırı yok.
- **Premium çözüm:** Pasif track için `onSurface @ 0.18`, thumb için `onSurface @ 0.6`.
- **Örnek:** Blossom özel `foreground` kullanımını kaldır, tek bir `switchTrackOff` token'ı tanımla.

### R5 — Yüksek · Sakura teması
- **Sorun:** Aynı vurgu renginde iki zıt kural: `theme_accents.dart:80-119` koyu `#16120B`, `theme_tokens.dart:160` beyaz, `composer_bar.dart:578` beyaz, `calendar_grid.dart:387` beyaz.
- **Neden sorun:** Aynı temada buton yazısı bazen koyu bazen beyaz — marka tutarlılığı yok.
- **Premium çözüm:** `accentOnFilled` tek rolü; tüm dolgulu yüzeyler bunu kullanır.
- **Örnek:** `accessibleAccentFill` sonucunu `ThemeTokens.accentOnFilled` alanına yaz, tüm `Colors.white` kullanımlarını buna bağla.

### R6 — Yüksek · Tüm ekranlar
- **Sorun:** Premium temalar token değil `id == 'blossom'` istisnaları: `theme_tokens.dart:102-103,106,109-113,141-145,160-161,185-186`, `home_deck_view.dart:79,101,152-158`, `day_card.dart:165-167`, `day_card_components.dart:100-102`, `day_entry_tile.dart:218-220`, `composer_bar.dart:156-161,201,344,365,576-583`, `settings_components.dart:213-218`, `calendar_grid.dart:193,387-389`.
- **Neden sorun:** Blossom dock backdrop'ini kaybediyor, ayrı gölge/switch/focus ring/animasyon alıyor. Yeni tema eklemek 12 dosya değiştirmek demek; drift kaçınılmaz.
- **Premium çözüm:** Tema farkları veri alanları olarak temsil edilmeli (`hasDockBackdrop`, `sendFill`, `accentOnFilled`).
- **Örnek:** `if (t.id == ...)` bloklarını `t.<alan>` erişimlerine çevir; `theme_tokens.dart` tek doğruluk kaynağı olsun.

### R7 — Yüksek · Çöküş / Migrasyon
- **Sorun:** `crash_screen.dart:78` ve `legacy_migration_screen.dart:393` `AppThemes.midnight` sabitliyor; satın alınan tema yok sayılıyor.
- **Neden sorun:** Kullanıcı en stresli anında (çöküş / veri aktarımı) ödediği temayı göremiyor. Tema sürekliliği satılan şeyin parçası.
- **Premium çözüm:** Tüm shell'ler kaydedilmiş temadan türetilmeli.
- **Örnek:** `_shell()` ve migration ekranı `AppThemes.byId(prefs.read(prefTheme))` kullanmalı.

### R8 — Yüksek · Toast / Tüm temalar
- **Sorun:** Semantik renk üç kaynaktan: `semantic_colors.dart:19-22` tema adlarını elle yazıyor (isDark token'ı var ama kullanılmıyor), `:8-11` sabit hex, `memoria_toast.dart:311,318-326` success/warning'i `MemoriaSemanticColors`'dan, error'u `tokens.danger`'dan alıyor.
- **Neden sorun:** Yeni bir koyu tema eklendiğinde otomatik olarak açık tema success rengini alır; tek kavram üç dilde konuşuluyor.
- **Premium çözüm:** Tüm semantik renkler `ThemeTokens.isDark` üzerinden türetilsin.
- **Örnek:** `SemanticColors.for(t.isDark)` tek fabrika; toast yalnızca bu fabrikayı çağırsın.

### R9 — Orta · Tüm ekranlar
- **Sorun:** Dört paralel tema→vurgu haritası kaymış: `theme_accents.dart:17` blossom `#AD3F64`, `theme_tokens.dart:111` `#A32A60`, `theme_extras.dart:518` `#A32A60`; `accentForeground`/`accentCaret` ölü, `caret` onları tekrarlıyor.
- **Neden sorun:** "Tek kaynak" iddiası aslında dört kaynak; bakım maliyeti ve görsel sapma.
- **Premium çözüm:** Bir `ThemePalette` sınıfı, diğer dosyalar ondan türetsin.
- **Örnek:** `theme_extras.dart` ve `theme_accents.dart` içindeki yinelenen map'leri sil, `ThemeTokens`'tan alan ekle.

### R10 — Orta · Kart / Takvim
- **Sorun:** Token dışı sabitler: `home_deck_view.dart:79 #F7CFE2` (aynı değer `theme_extras.dart:249`), `day_card.dart:166 #795462`, `theme_tokens.dart:103 #F8D8E8`, `:110 #8A6229`, `:111 #A32A60`, `:143 #90415F`, `:199 #1A0B08`; `calendar_chrome.dart:113-118` ve `calendar_grid.dart:21-25` fallback `Colors.white`.
- **Neden sorun:** Dört farklı pembe; açık temada fallback'e düşülürse beyaz-over-beyaz riski.
- **Premium çözüm:** Tüm renkler token; fallback'ler temadan gelsin.
- **Örnek:** Renk literal'I kullanılan her yeri `t.<token>` ile değiştir; CI'da `Color(0x` araması yasakla.

### R11 — Orta · Modal / Kart / Toast
- **Sorun:** Gradyan mantığı 4 yerde yeniden yazılmış (`lock_screen.dart:265-267`, `review_modal.dart:167-169`, `legacy_migration_screen.dart:476-480`), gölge çarpanları farklı (`day_card.dart:170`, `calendar_chrome.dart:45`, `day_entry_tile.dart:344`, `search_modal.dart:492-495`). `memoria_geometry.dart:178-186` depth token'ları var ama kullanılmıyor.
- **Neden sorun:** Aynı yüzey üst üste bindiğinde derinlik algısı tutarsız.
- **Premium çözüm:** Üç elevation seviyesi: ambient / focus / overlay.
- **Örnek:** `MemoriaGeometry.shadowAmbient/shadowFocus/shadowOverlay` tanımla, tüm kutuları buna bağla.

### R12 — Orta · Takvim / Ghost gün
- **Sorun:** Gelecek gün yalnızca `Opacity .84/.9` (`calendar_grid.dart:281-283`), hafta sonu alpha + renk (`:238-241,:250-252`), ghost hafta sonu sadece `t.highlight` (`deck_widgets.dart:490-491`) — durum yalnızca renkle kodlanmış.
- **Neden sorun:** Renk körlüğü ve düşük kontrastta durum kayboluyor.
- **Premium çözüm:** Durum metin/ikon/shape ile de iletilmeli.
- **Örnek:** Gelecek güne ince kesikli kenar, hafta sonuna küçük nokta; not sayısındaki `✦` zaten doğru örnek.

### R13 — Orta · Kart gölgesi / Ghost yıl
- **Sorun:** `dayText` sage/light/glass/blossom'da vurgudan, dim/midnight'da beyaz-alpha'dan türetiliyor (`theme_tokens.dart:575,615,737,779` vs `:653,693`); `home_deck_view.dart:152-158` üç "light" tema id'sini elle yazıyor; açık temada gölge ~4% = yok.
- **Neden sorun:** Aynı rol iki farklı yapı; yeni açık tema otomatik koyu ghost opacity alır.
- **Premium çözüm:** `t.isDark` üzerinden türetim; gölge her temada görünür ama yumuşak.
- **Örnek:** `ghostOpacity = t.isDark ? .55 : .6` yerine token.

### R14 — Orta · Ayarlar / Dialog
- **Sorun:** `onPrimaryContainer: entryText` açık temada 4.37:1 (`theme_tokens.dart:174-179`); `errorContainer = danger @ .12` üzerinde `danger` (`:201`); `accentSoft @ .12` dolgulu kontrol gibi durmuyor (`settings_components.dart:31-37,71,139`).
- **Neden sorun:** Seçili ve hatalı durumlar zayıf okunuyor.
- **Premium çözüm:** Container/foreground çiftleri için kontrast testi; dolgulu state için en az 8% dolgunluk.
- **Örnek:** `errorContainer = danger @ .18`, `onErrorContainer = danger.shade900`.

### R15 — Düşük · Tema seçici
- **Sorun:** 6 tema var (7 değil); `AppThemes.byId` ve dört `*.of` helper bilinmeyen id'yi midnight'e düşürüyor (`theme_tokens.dart:816-821`, `theme_extras.dart:70-77,333-340,446-453,499-506`). `ThemeTokens.label` Türkçe sabit ("Gece Yarısı", "Sakura") iken `AppStrings.themeLabel` yerelleştirilmiş ("Gece", "Kiraz Çiçeği").
- **Neden sorun:** Bozuk kayıt sessizce ücretsiz midnight'e düşüyor; aynı tema iki isimle anılıyor.
- **Premium çözüm:** Bilinmeyen id için görünür uyarı + güvenli fallback; tek isim kaynağı.
- **Örnek:** `ThemeTokens.label` alanını sil, `AppStrings.themeLabel` kullan.

---

## 2. Tipografi

### T1 — Kritik · Çöküş / Migrasyon
- **Sorun:** `crash_screen.dart:85-86`, `legacy_migration_screen.dart:407-408`: `TextScaler.clamp(min:.85, max:1.8)`.
- **Neden sorun:** WCAG 1.4.4 %200 ister; kullanıcı tercihi kırpılıyor, `.85` alt sınır metni küçültüyor. Üstelik yorum "1.8'e kadar korunur" diyor — doğru değil.
- **Premium çözüm:** Tam ölçek, gerekiyorsa kaydırılabilir içerik; asla üst sınır koyma.
- **Örnek:** `.clamp(minScaleFactor: 1.0)` veya hiç clamp yok; uzun metin `SingleChildScrollView`.

### T2 — Yüksek · Tüm ekranlar
- **Sorun:** `theme_tokens.dart:288-304` TextTheme var ama 154 `fontSize` literal'i, 21 farklı değer (9,10,10.5,11,11.5,12,12.5,13,13.5,14,14.5,15,16,17,18,19,20,22,26,36).
- **Neden sorun:** Aynı hiyerarşi dört farklı boyutta; tasarım sistemi yok.
- **Premium çözüm:** 5–7 kademeli `AppType` ölçeği, tüm ekranlar onu kullanır.
- **Örnek:** `display26/600, title20/700, body15/400, label13/600, caption11/500`.

### T3 — Yüksek · Zaman tüneli
- **Sorun:** `timeline_modal.dart:513-520` hem `fontWeight.w500` hem `FontVariation.weight(450/480)` veriyor; `theme_tokens.dart:283-287,501-508` bunun 400'e düzleştiğini belgeliyor.
- **Neden sorun:** Biri ölü; istenen ağırlık ya kayboluyor ya da `fontWeight` etkisiz.
- **Premium çözüm:** Tek mekanizma: ya `fontWeight` ya `fontVariations`.
- **Örnek:** Variable font için yalnızca `FontVariation.weight`, `fontWeight: null`.

### T4 — Yüksek · Başlık / Composer / Modal
- **Sorun:** 5 glyph özel font (`navigation_symbols.dart:6-12`), 138 `Icons.*` kullanımı, elle çizilen tüy (`feather_icon.dart`), emoji ikonlar. Aynı ekranda farklı stroke ve optik boyut.
- **Neden sorun:** Linear/Revolut tek aile kullanır; burada dört dil karışıyor.
- **Premium çözüm:** Tek ikon ailesi, sabit 20/24 optical size.
- **Örnek:** Material Symbols Rounded'a geç, `FeatherIcon`'u sil, emoji'leri arayüzden çıkar.

### T5 — Orta · Review / Composer / Timeline / Takvim
- **Sorun:** Emoji ikon: `review_modal.dart:130` 26px 🕊️, `composer_bar.dart:443` 12px ✏️, `timeline_modal.dart:309` 36px 🕰️, `calendar_grid.dart:349` / `deck_widgets.dart:509` 9px ✦.
- **Neden sorun:** Emoji metrikleri OS'e göre değişir, ağırlık/tracking ayarlanamaz, el yapımı boyutlar.
- **Premium çözüm:** Emoji yalnızca kullanıcı içeriğinde; arayüz ikonu ikon fontundan.
- **Örnek:** ✅ yerine `Icons.check_rounded`, 🚀 yerine `Icons.arrow_forward_rounded`.

### T6 — Yüksek · Ghost gün / Yıl bandı
- **Sorun:** `memoria_geometry.dart:128 ghostCompactLabelSize=9`, `:136 ghostYearCaptionSize=8`; `deck_widgets.dart:487-488 softWrap:false, maxLines:1` ellipsis yok.
- **Neden sorun:** 8–9px okunamaz; büyütme/uzun dil kırpılır.
- **Premium çözüm:** Minimum 11px caption, sarma veya ellipsis.
- **Örnek:** 12px label, `maxLines: 2`, `TextOverflow.ellipsis`.

### T7 — Yüksek · Kaydırma ipucu
- **Sorun:** `day_swipe_hint.dart:173-183 softWrap:false`, font viewport genişliğinden türetilip 10–12px'e clamp (`:228-234`), `TextScaler` yok. Almanca "Vorheriger Tag", Portekizce "Próximo dia" iki kolonu dolduruyor.
- **Neden sorun:** %200 metinde 12px→24px olur ve kırpılır.
- **Premium çözüm:** TextScaler'a saygı, ihtiyaç halinde tek satır yerine iki satır.
- **Örnek:** `fontSize: 12 * MediaQuery.textScalerOf(context).scale(1)`, `softWrap: true`.

### T8 — Orta · Ayarlar / Tema kutucuğu
- **Sorun:** `settings_screen.dart:480-486` `offlineStorageNotice` 11.5px ellipsis; Almanca/Portekizce uzun metin kırpılıyor. `settings_appearance_controls.dart:79-88` tema etiketleri 2 satır/ellipsis. `composer_bar.dart:312` composer ipucu tek satır.
- **Neden sorun:** Yerelleştirme görsel olarak kusuyor.
- **Premium çözüm:** Uzun metinler için 3 satır veya dynamic height.
- **Örnek:** `maxLines: 3`, dialog genişliğinde sarma.

### T9 — Orta · Takvim / Kart / Tarih
- **Sorun:** Büyük harf `day_card_components.dart:28-30` sadece Türkçe `i→İ`, `ß→SS` yok; hafta günü `TimelineStrings`, `DateLabels.weekdays`, `calendar_grid.dart:12-13` olmak üzere üç kaynak.
- **Neden sorun:** Aynı kavram üç dilbilgisiyle üretiliyor.
- **Premium çözüm:** Tek `DateLabels` kaynağı, `toUpperCase()` yerine locale-aware casing.
- **Örnek:** `intl` / `DateLabels.weekday(date, language)` her yerde.

### T10 — Orta · Ana ekran
- **Sorun:** `date_labels.dart:243-255 longDate`, `:258-272 format`, `home_deck_view.dart:33,381,470` 年/년 eki — aynı tarih üç dilbilgisinde.
- **Neden sorun:** Kullanıcı aynı ekranda üç tarih formatı görüyor.
- **Premium çözüm:** Bağlama göre tek kural: kart başlığı `longDate`, sıra numarası `format`, ghost yıl sadece yıl.
- **Örnek:** Ghost 年/년 ekini kaldır, yalnızca rakam.

### T11 — Orta · Takvim
- **Sorun:** `calendar_modal.dart:286-289 name.substring(0,3)` — aksan/CJK için güvenli değil; `DateLabels.monthAbbrev` var ama kullanılmıyor.
- **Neden sorun:** Aynı ay takvimde ve ghost günlerde farklı kısaltılıyor.
- **Premium çözüm:** `DateLabels.monthAbbrev` tek kaynak.
- **Örnek:** `monthAbbrev(11,'tr')` → "Kas".

### T12 — Orta · Ghost yıl
- **Sorun:** `ghost_year.dart:189`, `deck_widgets.dart:497` `FontFeature.tabularFigures()` isteniyor ama fontta `tnum` doğrulanmadı.
- **Neden sorun:** Odometre animasyonu titreyebilir.
- **Premium çözüm:** Font özelliğini doğrula veya sabit genişlikli container kullan.
- **Örnek:** Her rakam için `SizedBox(width: 18)` + center.

### T13 — Orta · Çöküş / Takvim
- **Sorun:** `theme_tokens.dart:288-304` stiller tanımlı ama `crash_screen.dart:182-192,206-214,236-244,255-263,277-282`, `calendar_chrome.dart:106-119`, `calendar_grid.dart:15-26` `copyWith(color:)` + elle fallback kullanıyor.
- **Neden sorun:** Fallback'ler açık temada yanlış; stil tanımı iki kez yazılıyor.
- **Premium çözüm:** Tek `AppType` stilleri, renk override'ı token'dan.
- **Örnek:** `style: t.text.body.copyWith(color: t.<rol>)`.

### T14 — Orta · Çöküş
- **Sorun:** `crash_screen.dart:252-255` stack trace'i display font'unda (Outfit 11px) gösteriyor; sebep golden test.
- **Neden sorun:** Test kısıtı ürün tipografisini belirliyor; tanılama okunamıyor.
- **Premium çözüm:** Monospace ailesi tanımla, debug katmanında kullan.
- **Örnek:** `fontFamily: 'JetBrainsMono'` (veya mevcut monospace) yalnızca diagnostics.

### T15 — Orta · Çöküş
- **Sorun:** `crash_screen.dart:200-215` hata mesajı `maxLines:3, ellipsis`; tam metin sadece Semantics label'da.
- **Neden sorun:** Gören kullanıcı hatanın nedenini okuyamaz.
- **Premium çözüm:** İlk satır özet, detay ayrı bir genişletilebilir alan.
- **Örnek:** `Text(message, maxLines: 4)` + "Ayrıntılar" ExpansionTile.

### T16 — Düşük · Tüm ekranlar
- **Sorun:** letter-spacing 1.4/1.5/1.2/−0.01/−0.12/0.1–0.7; line-height 1–1.6 arası 10 değer.
- **Neden sorun:** Ritim yok, her widget kendi tipografisini icat ediyor.
- **Premium çözüm:** Tracking/leading ölçeği: `tight=-0.02, normal=0, wide=0.08, caps=0.12`.
- **Örnek:** `AppType.caption.copyWith(letterSpacing: .12)`.

### T17 — Düşük · Masaüstü üst çubuk / Timeline
- **Sorun:** `home_deck_view.dart:646-659` marka 20/600 + elle `fontFamily`, 9px/1.5 tracking caption; `timeline_modal.dart:441-459` 15/700 + 10.5/700 rozet.
- **Neden sorun:** M3 stilleri varken elle yazılmış; tutarsız hiyerarşi.
- **Premium çözüm:** `AppType.title/caption` kullan.
- **Örnek:** `Text('Memoria', style: t.text.title)`.

---

## 3. Butonlar ve Dokunma Alanları

### B1 — Kritik · Takvim
- **Sorun:** `calendar_grid.dart:131 mainAxisExtent: 34`; hücre `:286-288` `minHeight:44` diyor ama sıkı kısıt 34'e indiriyor. Parite testi sadece beyanı okuyor (`calendar_modal_parity_test.dart:279-282`).
- **Neden sorun:** 3px aralıklı 34dp hücreler yanlış dokunma fabrikası; 44dp iddiası kurgu.
- **Premium çözüm:** Gerçek RenderBox ölçen test; `minHeight` yerine grid extent 44.
- **Örnek:** `mainAxisExtent: 44`, `crossAxisSpacing: 8`.

### B2 — Kritik · Ayarlar
- **Sorun:** `settings_components.dart:195-224` satır `InkWell.onTap: () => onChanged(!value)`, içte `Switch.onChanged: (_) => onChanged(!value)` — aynı olay iki kez tetikleniyor.
- **Neden sorun:** Kullanıcı switch'e basınca değer iki kez değişip geri dönüyor; "bozuk" algısı.
- **Premium çözüm:** Ya tüm satır tıklanabilir ya sadece switch; ikisi birden değil.
- **Örnek:** `InkWell(onTap: null)`, `Switch(onChanged: onChanged)`, satır için ayrı `Semantics(button:true)`.

### B3 — Kritik · Ana ekran
- **Sorun:** `ghost_year.dart:414-428` 22px banta 44px hit box; `home_deck_view.dart:452-487` bandı kartın üstüne çiziyor. Kart başlığı `top:5` (`day_card.dart:229-249`).
- **Neden sorun:** Görünmez yıl hedefi başlık butonlarının üst 11px'ini yutuyor; Settings/Calendar'a basınca yıl değişiyor.
- **Premium çözüm:** Görünür alanla dokunma alanı aynı olmalı; overlay hit-test engellenmeli.
- **Örnek:** 22px banda `HitTestBehavior.translucent` + yalnızca rakam区域 44px, kart başlığı üstüne `IgnorePointer`.

### B4 — Kritik · Onboarding
- **Sorun:** `onboarding_modal.dart:489-495 childAspectRatio: 4.2` → ~35–39px hücre; `onboarding_graphics.dart:42-43` çip 44px, 8px spacing yeniyor.
- **Neden sorun:** İlk açılışta çipler üst üste biniyor — en görünür ekranda özensizlik.
- **Premium çözüm:** Hücre yüksekliği içeriğe göre; `Wrap` kullan.
- **Örnek:** `Wrap(spacing:8, runSpacing:8, children: chips)`.

### B5 — Yüksek · Onay diyalogları
- **Sorun:** `settings_dialogs.dart:55,166` Vazgeç/Onayla arası 4dp; her buton ≥88×44.
- **Neden sorun:** PIN kaldırma/Safe Mode gibi yıkıcı eylemde kayma riski.
- **Premium çözüm:** En az 8dp, tercihen 12dp; yıkıcı buton sağda ve farklı ton.
- **Örnek:** `SizedBox(width: 12)`.

### B6 — Yüksek · Takvim
- **Sorun:** `calendar_chrome.dart:230,332` "Aylık özet"/"PDF"/"Bugün" `minHeight:36`, 11px yazı, PDF tooltip yok.
- **Neden sorun:** Modalın ana eylemleri 8dp altında ve soluk.
- **Premium çözüm:** 44dp, 13px label, ikonlu tooltip.
- **Örnek:** `minimumSize: Size(0,44)`, `Tooltip(message: ...)`.

### B7 — Yüksek · Ayarlar
- **Sorun:** `settings_dialogs.dart:215-219` seçenek satırları 12px padding + 14px yazı ≈38dp, `minHeight` yok.
- **Neden sorun:** Aynı ayar akışında dokunma fiziği farklı.
- **Premium çözüm:** `BoxConstraints(minHeight:44)` her satırda.
- **Örnek:** `SettingsOptionsDialog` satırını `SettingsActionRow` ile aynı kısıta bağla.

### B8 — Yüksek · Ana ekran
- **Sorun:** `home_deck_view.dart:439-449` `journal.message` composer'dan sonra çıplak `Column` içinde, `Padding(bottom:4)`, yatay inset yok, SafeArea yok.
- **Neden sorun:** Hata mesajı ekran kenarına yapışıyor, toast host ile yarışıyor.
- **Premium çözüm:** Tüm mesajlar tek toast kanalından, 16dp inset.
- **Örnek:** `MemoriaToastHost` çağrısı, `Padding(horizontal:16)`.

### B9 — Yüksek · Ana ekran
- **Sorun:** `memoria_toast.dart:113-119` ve `storage_error_notice.dart:49-54` ikisi de `bottom+92`, Center.
- **Neden sorun:** Aynı anda görünürse üst üste biniyor.
- **Premium çözüm:** Tek bildirim yığını, diğeri yukarı kaydırılır.
- **Örnek:** `Column(mainAxisSize:min)` içinde sıralı iki kart.

### B10 — Yüksek · Geniş ekran
- **Sorun:** `home_deck_view.dart:1051 hideRestingPreviews: cardSize.width > 380`; two-pane kart 560px (`home_deck_layout.dart:13`) → komşu gün önizlemeleri kalıcı kapalı.
- **Neden sorun:** Uygulamanın imza gesti tam da en profesyonel görünmesi beklenen geniş ekranda yok.
- **Premium çözüm:** Önizlemeler ölçeklenir, gizlenmez.
- **Örnek:** `hideRestingPreviews: false`, ghost genişliği `min(gutter, 96)`.

### B11 — Yüksek · Geniş ekran
- **Sorun:** `wideDeckMaxWidth=560` (`home_deck_layout.dart:13`), gövde 15px/1.6 (`day_entry_tile.dart:278-286`) → 70+ karakter/satır.
- **Neden sorun:** Okuma ölçüsü çok uzun; `cardMaxWidth=380` token'ı aşılmış.
- **Premium çözüm:** Maksimum 480px kart, metin 15px/1.5, satır ~60 karakter.
- **Örnek:** `wideDeckMaxWidth = 480`.

### B12 — Yüksek · 320px ekran
- **Sorun:** `home_deck_view.dart:147-150` gutter 16px, ghostWidth=min(gutter,64)=16; içinde 13px rakam + 9px label.
- **Neden sorun:** `FittedBox` ile okunmaz lekeye dönüşüyor.
- **Premium çözüm:** Dar ekranda ghost gizlenir veya tek rakam gösterilir.
- **Örnek:** `if (gutter < 32) ghostWidth = 0`.

### B13 — Yüksek · Composer
- **Sorun:** `composer_bar.dart:531-541` fotoğrafı temizleyen `Icons.close` tooltip'i `_strings.deleteEntry`.
- **Neden sorun:** Geri alınabilir ek unsuru için yıkıcı etiket; gerçek silme eylemiyle karışıyor.
- **Premium çözüm:** "Fotoğrafı kaldır" ayrı metin.
- **Örnek:** Yeni `removePhoto` anahtarı, 7 dile ekle.

### B14 — Yüksek · Composer
- **Sorun:** `composer_bar.dart:356-367` gönder `onPressed:null` iken `_SendButton` idleSurface + navButtonBorder; dice/ekle ile aynı görünüm (`:581-602`, `:230-238`).
- **Neden sorun:** En önemli aksiyon görünmüyor; üç eşit ikon.
- **Premium çözüm:** Pasif durumda bile birincil ton (düşük opaklıkta dolgu), aktifken tam dolgu.
- **Örnek:** `idleSurface = t.highlight @ .18`, `enabledSurface = t.highlight`.

### B15 — Yüksek · Yedekleme
- **Sorun:** `backup_modal.dart:741-769` şifreli/düz yedek aynı `actionLabel`; fark sadece `:846-851` 10.5px alt yazı.
- **Neden sorun:** Veri kaybı akışında güvenli olanı ayırt edemiyor.
- **Premium çözüm:** Şifreli = birincil FilledButton + kilit ikonu; düz = ikincil metin buton.
- **Örnek:** "Şifreli yedek al (önerilen)" / "Düz JSON (gelişmiş)".

### B16 — Yüksek · Yedekleme
- **Sorun:** `backup_modal.dart:846-851` alt metin `maxLines`/`overflow` yok; yerel dilde satır kayıyor; InkWell'de `Semantics(button:true,label:)` yok.
- **Neden sorun:** Buton yüksekliği bozuluyor, ekran okuyucu üç metin parçası okuyor.
- **Premium çözüm:** Sabit yükseklik + 2 satır + Semantics.
- **Örnek:** `ConstrainedBox(minHeight:64)`, `Semantics(button:true,label:actionLabel)`.

### B17 — Yüksek · Onboarding
- **Sorun:** `onboarding_modal.dart:530-561` dört 44×44 nokta, 0px aralık.
- **Neden sorun:** Yanlış sayfa seçimi kolay; ilk akışta güven kaybı.
- **Premium çözüm:** Görünür nokta 8px, dokunma 44px, aralık 8px.
- **Örnek:** `SizedBox(width:52, height:44)` her nokta için.

### B18 — Yüksek · Gün kartı
- **Sorun:** `day_card_header_navigation.dart:216-225` `onPressed:null` iken IconButton yine ripple + tam renk; `_handlePressed` sessiz `return` (`:150-155`).
- **Neden sorun:** Étkin görünen ama çalışmayan butonlar.
- **Premium çözüm:** `onPressed: widget.onPressed`, disabled görsel durum.
- **Örnek:** `IconButton(onPressed: w.onPressed, color: w.onPressed==null ? t.secondaryText : t.highlight)`.

### B19 — Yüksek · Ayarlar
- **Sorun:** `settings_screen.dart:268-275` ve `settings_purchase.dart:152-167` aynı `Key('iap_restore')` ile iki Restore eylemi; ikisi birden görünür.
- **Neden sorun:** Test/key belirsizliği, kullanıcı iki aynı eylem görüyor.
- **Premium çözüm:** Tek Restore girişi; satın alma kartında ikincil bağlantı.
- **Örnek:** `Key('iap_restore_footer')` ve `Key('iap_restore_inline')` ayrımı, biri gizli.

### B20 — Yüksek · Satın alma
- **Sorun:** `settings_purchase.dart:73-79,141-148,154-167` İzle/Buy/Restore çıplak TextButton 12px; fiyat yok, fayda yok.
- **Neden sorun:** Ürünü finanse eden CTA en sessiz kontrol.
- **Premium çözüm:** Başlıklı ürün kartı, fiyat, 3 fayda satırı, bir dolu satın alma butonu, ikincil "7 gün reklamla".
- **Örnek:** Day One / Revolut ürün kartı düzeni.

### B21 — Orta · Ana ekran
- **Sorun:** `home_deck_view.dart:343-345 FAB offset = gutter + fabRight - 6`; yorum "15px fazla geldi, 6px çek". Header Android'de 48, diğer yerde 44 (`day_card_header_navigation.dart:161-163`).
- **Neden sorun:** Token'a gizli düzeltme; aynı ekranda iki target boyutu.
- **Premium çözüm:** Tek 48dp target, token'a sadakat.
- **Örnek:** `fabRight` değerini 9 yap, `-6` sil.

### B22 — Orta · Ana ekran
- **Sorun:** `home_deck_view.dart:303-311` sürükleme ipucu `left:16,right:16,bottom:12`; FAB `bottom:8`, 94px genişleme.
- **Neden sorun:** Geçici geri bildirim kalıcı navigasyonla çakışıyor.
- **Premium çözüm:** İpucu FAB'ın üstünde veya solunda, asla aynı kutu.
- **Örnek:** `bottom: 64`.

### B23 — Orta · Ana ekran
- **Sorun:** `day_swipe_hint.dart:238-243 bottom:47`; FAB 44–94px, aralık kesişiyor.
- **Neden sorun:** 72 saatlik ipucu FAB bandına giriyor.
- **Premium çözüm:** `bottom: fabHeight + 24`.
- **Örnek:** `bottom: MemoriaGeometry.fabHeight + 20`.

### B24 — Orta · Dialog / Toast
- **Sorun:** `app_dialog.dart:178-184 blur32/offset12`, `memoria_toast.dart:201-206 blur24/offset10`, `day_entry_menu.dart:225-231 radius*1.25/offset12`.
- **Neden sorun:** Üst üste binen yüzeylerde derinlik tutarsız.
- **Premium çözüm:** İki shadow token, hepsi onları kullanır.
- **Örnek:** `MemoriaGeometry.shadowOverlay` her katman için.

### B25 — Orta · Masaüstü üst çubuk (yeni)
- **Sorun:** `home_deck_view.dart:625-631` ikonlar `t.highlight`; mobil başlık `navigationIcon ?? foreground` (`day_card_header_navigation.dart:164,216-221`), composer `t.foreground`.
- **Neden sorun:** 1200px eşiğinde aynı dört eylemin rengi değişiyor — breakpoint kaynaklı kimlik sapması.
- **Premium çözüm:** `t.navigationIcon` tek kaynak.
- **Örnek:** `color: t.navigationIcon ?? t.foreground`.

### B26 — Orta · Ayarlar
- **Sorun:** `settings_screen.dart:216-220 available = screenHeight - topPadding - 76`, clamp [340,680].
- **Neden sorun:** 76 hiçbir token'a karşılık gelmiyor; kısa yatay pencerede 340px panel sıkışıyor.
- **Premium çözüm:** Tüm değerler token'lardan toplansın.
- **Örnek:** `available = h - (headerH + islandTop + islandBottom)`.

### B27 — Orta · Ayarlar
- **Sorun:** `settings_screen.dart:233-254` mesaj yokken bile `Padding(top:8)` + `SizedBox(10)` = 18px ölü boşluk.
- **Neden sorun:** Her açılışta gereksiz boşluk.
- **Premium çözüm:** Mesaj yoksa widget hiç eklenmesin.
- **Örnek:** `if (_message != null) ...`.

### B28 — Orta · Güvenlik
- **Sorun:** `settings_security_view.dart:97,109` ayırıcılar `if (_moreOptions)` dışında; kapalıyken üç ayırıcı üst üste.
- **Neden sorun:** Noktalama hatası gibi; island sonunda yalnız çizgi.
- **Premium çözüm:** Ayırıcılar görünür içeriğe bağlı olsun.
- **Örnek:** `if (_moreOptions) Divider(...)`.

### B29 — Orta · Ayarlar
- **Sorun:** `settings_appearance_view.dart:192-209` dil seçici ~42–44dp, sadece ince accentBorder; üstteki tema kutucuklarından çok daha sessiz.
- **Neden sorun:** Birincil ayar pasif etiket görünümünde.
- **Premium çözüm:** Diğer ayar satırlarıyla aynı yüzey ve 48dp.
- **Örnek:** `SettingsActionRow` kullan.

### B30 — Orta · Tema seçici
- **Sorun:** `settings_appearance_controls.dart:90-104` kilitli temalar tam doygunlukta, sadece 12px kilit ikonu; seçili 12px check.
- **Neden sorun:** Kullanılabilirlik tek bakışta belli değil.
- **Premium çözüm:** Kilitli = %60 opaklık + fiyat rozeti; seçili = dolu kenarlık.
- **Örnek:** `Opacity(opacity:.55)` + "₺" rozet.

### B31 — Orta · Kilit modu
- **Sorun:** `settings_lock_controls.dart:65-81` son kutucuğa da `right:6`; grup optik kaymış.
- **Neden sorun:** Üç kolonlu segmentasyon dengesiz.
- **Premium çözüm:** Son elemana padding yok.
- **Örnek:** `Padding(right: i == last ? 0 : 6)`.

### B32 — Orta · Ayarlar
- **Sorun:** `settings_screen.dart:396-464` ve `settings_components.dart:258-274` `Material → InkWell → Container` çift katman, çift radius/background.
- **Neden sorun:** Gereksiz derinlik, ripple kırpma tutarsız.
- **Premium çözüm:** Tek Material + tek InkWell.
- **Örnek:** `InkWell(borderRadius: radius, child: Row(...))`.

### B33 — Orta · Tam kart reklam
- **Sorun:** `full_card_native_ad.dart:252-280 Positioned(top:8,right:8)` 44dp IconButton; notch/status alanına giriyor.
- **Neden sorun:** Ergonomi ve görsel olarak sıkışık; reklam alanıyla çakışıyor.
- **Premium çözüm:** En az 16dp inset, SafeArea.
- **Örnek:** `SafeArea(child: Positioned(top:16,right:16))`.

### B34 — Orta · Arama
- **Sorun:** `search_modal.dart:252-261` kapatma ikonu 24px; `memoria_close_button.dart:17` 16, `settings_components.dart:98` 20, takvim/timeline 16.
- **Neden sorun:** Bir modalın ikonu diğerlerinin %50 büyük.
- **Premium çözüm:** `MemoriaCloseButton` her yerde.
- **Örnek:** `MemoriaCloseButton(onPressed: ...)`.

### B35 — Orta · Composer
- **Sorun:** `composer_bar.dart:429-436 horizontal:68`, `left:12`, radius 12 — 68 = 12+48+8 tesadüfen.
- **Neden sorun:** Geometri değişince hizalama sessiz bozulur.
- **Premium çözüm:** Token'lardan türet.
- **Örnek:** `composerHorizontalPadding + composerControl + composerAttachmentGap`.

### B36 — Orta · Takvim
- **Sorun:** `calendar_grid.dart:129-134` gün 34, yıl seçici `:443-448` 44 — aynı bileşende iki fizik.
- **Neden sorun:** Mod değişince target küçülüyor.
- **Premium çözüm:** Her iki mod 44.
- **Örnek:** `mainAxisExtent: 44` gün grid'ine de.

### B37 — Orta · Tema
- **Sorun:** `theme_tokens.dart:392-401 CardTheme elevation:0, shadow yok`; `day_card.dart:164-182` elle gölge.
- **Neden sorun:** Material Card ile özel kart iki derinlik sistemi.
- **Premium çözüm:** CardTheme'e gölge ver, özel kartı sadeleştir.
- **Örnek:** `CardThemeData(elevation: 0, shadowColor: ..., ...)` + `shape` ile BoxDecoration.

### B38 — Orta · Bottom sheet
- **Sorun:** `memoria_geometry.dart:192 sheetMaxHeightFraction=.86` ölü; `theme_tokens.dart:433 maxHeight:720` sabit.
- **Neden sorun:** 800px yüksek pencerede %90, 500px telefonda neredeyse tam ekran.
- **Premium çözüm:** Token uygulanmalı, üst sınır ekran oranıyla.
- **Örnek:** `ConstrainedBox(maxHeight: h * .86)`.

### B39 — Orta · Not kutucuğu
- **Sorun:** `day_entry_tile.dart:99 padding 14/8`, `:106 radius 18`, `:122 spreadRadius 4` — kayıt dışı.
- **Neden sorun:** Kart-in-kart köşe hiyerarşisi kayıyor.
- **Premium çözüm:** Radius/padding token'ları.
- **Örnek:** `radiusControl=20`, `paddingEntry=12`.

### B40 — Orta · Zaman tüneli
- **Sorun:** `timeline_modal.dart:295-328` boş durum `SizedBox(height:220)` + 28px padding, liste %60 ekran.
- **Neden sorun:** Kısa pencerede boş durum modalı yutuyor.
- **Premium çözüm:** İçerik kadar yer, min 120px.
- **Örnek:** `ConstrainedBox(minHeight:120, maxHeight:200)`.

### B41 — Düşük · Başlık
- **Sorun:** `day_card_header_navigation.dart:205-210 blur8/offset2` elle; `shadowBlurXs=8`, `shadowOffsetSm=2` var (`memoria_geometry.dart:178,183`).
- **Neden sorun:** Aynı derinlik iki kaynak.
- **Premium çözüm:** Token kullan.
- **Örnek:** `BoxShadow(blurRadius: MemoriaGeometry.shadowBlurXs)`.

### B42 — Düşük · Modallar
- **Sorun:** Kapatma ikonu 16/20/16/20 dört varyant (`memoria_close_button.dart:17`, `settings_components.dart:98`, `timeline_modal.dart:279-284`, `storage_error_notice.dart:350-357`).
- **Neden sorun:** Paylaşılan bileşen aslında paylaşılmıyor.
- **Premium çözüm:** Tek bileşen, tek boyut.
- **Örnek:** `MemoriaCloseButton(size: 18)`.

### B43 — Düşük · Gün başlığı
- **Sorun:** `day_card_header_navigation.dart:41-118` dört eşit IconButton, gruplama/yok, 1px border @14%.
- **Neden sorun:** Kontrol paneli gibi; hiyerarşi yok.
- **Premium çözüm:** Birincil (takvim) dolu, diğerleri metin/ikon.
- **Örnek:** Search ve Timeline ikon + tooltip, Settings ayrı grupta.

### B44 — Düşük · Kaydırma ipucu
- **Sorun:** `swipe_nudge_overlay.dart:54-62,98-104` padding 9/6, 116px, blur12, 64px daire, 44×48 — kayıt dışı.
- **Neden sorun:** Premium kartın üstüne yapışmış one-off derinlik.
- **Premium çözüm:** Token'lar ve tek ok.
- **Örnek:** Bkz. P15.

### B45 — Düşük · Onboarding
- **Sorun:** `onboarding_modal.dart:170-172` 440px, diğer modallar 420 (`app_dialog.dart:25,106-109`); blur 50–60/offset25 sadece burada.
- **Neden sorun:** İlk ekran her sonraki ekrandan 20px geniş ve aşırı gölgeli.
- **Premium çözüm:** `MemoriaGeometry.modalMaxWidth` her yerde.
- **Örnek:** `maxWidth: 420, blur <= 24`.

---

## 4. Yerleşim, Oranlar, Kartlar ve Pencereler

### L1 — Yüksek · Tüm ekranlar
- **Sorun:** 2,3,4,5,6,8,10,12,14,16,18,20,22,24px rastgele `SizedBox`; 4/8 grid yok.
- **Neden sorun:** Ritim yok, her ekran farklı nefes alıyor.
- **Premium çözüm:** `spaceXs4/Sm8/Md16/Lg24`.
- **Örnek:** Tüm `SizedBox(height: 7)` → `SizedBox(height: spaceSm)`.

### L2 — Yüksek · Tüm ekranlar
- **Sorun:** 23 elle `BorderRadius.circular` (12 on kez; ayrıca 4,7,9,10,14,16,18).
- **Neden sorun:** Köşe hiyerarşesi yok; kart 28, modal 24, kontrol 20 arasında kayıyor.
- **Premium çözüm:** Üç radius token.
- **Örnek:** `radiusCard/radiusControl/radiusChip`.

### L3 — Yüksek · Toast / Menü / Onboarding / Dialog
- **Sorun:** `BackdropFilter` opak fill'in arkasına uygulanıyor (`memoria_toast.dart:185-199`, `day_entry_menu.dart:211-223`, `onboarding_modal.dart:148-154`, `storage_error_notice.dart:252-253,335-336`, `app_dialog.dart:66-70`), scrim blur 30/32.
- **Neden sorun:** Boşa GPU, yapay derinlik; Day One/Apple Journal düz translucent kullanır.
- **Premium çözüm:** Blur yalnızca glass kartta; opak yüzeylerde kaldır.
- **Örnek:** `if (t.hasGradient) BackdropFilter(...)`.

### L4 — Yüksek · Ana ekran sağ panel (yeni)
- **Sorun:** "Rastgele Anı" paneli seçili günün son 3 notunu gösteriyor ve aynı başlık butonda tekrar ediyor (`home_deck_view.dart:756-769,780-808`).
- **Neden sorun:** Etiket yalan, bilgi tekrarı; kullanıcı rastgele beklerken aynı günü görüyor.
- **Premium çözüm:** Gerçek rastgele girdi göster veya paneli "Bu günün son anıları" diye adlandır.
- **Örnek:** `_memoryPanePick` state'i, `Refresh` ikonu; buton etiketi "Başka bir anı".

### L5 — Orta · Masaüstü düzen (yeni)
- **Sorun:** Üst çubuk/3 panel `width >= 1200/1440` eşiğine bağlı; Windows'a özel değil, geniş tablet/web'de de çıkıyor.
- **Neden sorun:** Kullanıcı "Windows için yaptık" sanıyor ama Android tablet'te de görünür; test/platform beklentisi yanlış.
- **Premium çözüm:** Ya açıkça responsive olduğunu belgekle ya `defaultTargetPlatform == windows` ile sınırla.
- **Örnek:** Dokümanda "genişlik tabanlı" ifadesi korundu; alternatif `showChrome = isDesktopDesktop && wide`.

### L6 — Orta · Golden'lar
- **Sorun:** `card_empty.png` ve `theme_*.png` ekranın yarısını boş bırakıyor; kart üstte, altında ölü alan.
- **Neden sorun:** Dengesiz kompozisyon; premium uygulamalar boşluğu bilinçli kullanır, burada kalmış gibi.
- **Premium çözüm:** Kart dikey ortalanmalı veya alt boşluk bir eylemle doldurulmalı.
- **Örnek:** `Center(child: card)` + composer dock sabit altta.

### L7 — Orta · Onboarding
- **Sorun:** `onboarding_story_graphics.dart:44-68` 178×96 mini kart, 9/10/12px yazı, 10–12px ikon.
- **Neden sorun:** Okunamayan sahte UI; Apple Journal gerçek ölçekte önizleme kullanır.
- **Premium çözüm:** Gerçek gün kartı veya tek satırlık soyut illüstrasyon.
- **Örnek:** Minimum 12px yazı, 16px ikon.

### L8 — Orta · Ghost yıl
- **Sorun:** `ghost_year.dart:180-197` 13–25px glow `TextShadow`, letterSpacing 1; `:299-315` 8px caption; rakam `TextScaler` dışında.
- **Neden sorun:** Neon görünüm, büyük metinde band büyüyüp rakam küçük kalıyor.
- **Premium çözüm:** Glow yok, yalnızca position+opacity; caption ≥12px.
- **Örnek:** Revolut sayı geçişi.

### L9 — Orta · Ana ekran arka plan
- **Sorun:** `memoria_blobs.dart:117-143` midnight blob kodu var ama `home_deck_view.dart:94 t.hasGradient` sadece glass'te true — ölü kod. `:101-119` tüm non-blossom temalara yarı ekran gradyan.
- **Neden sorun:** Gereksiz katman ve ölü kod.
- **Premium çözüm:** Ambient yalnızca glass'te; diğer temalar düz.
- **Örnek:** `if (t.id == 'glass') MemoriaBlobs(...)`.

### L10 — Orta · Tüm ekranlar
- **Sorun:** 13 süre + 130/110/240/300ms one-off, dört curve (`memoria_geometry.dart:93-113`, `composer_bar.dart:167,266-268,592-615`, `day_card_header_navigation.dart:183-187`, `full_card_native_ad.dart:55-58`, `settings_screen.dart:289-296`).
- **Neden sorun:** Koreografi yok; her bileşen kendi ritmini icat ediyor.
- **Premium çözüm:** quick120 / standard220 / deliberate400, tek ease-out.
- **Örnek:** `MotionDuration.quick/standard/deliberate`.

---

## 5. Kullanıcı Deneyimi

### U1 — Kritik · Ana ekran
- **Sorun:** `home_deck_motion.dart:108-117 beforeNavigate` → `full_card_ad_flow.dart:301-345` `true` dönüp reklam açıyor; swipe iptal. `full_card_native_ad.dart:224-230` tüm deck'i opaque kapatıyor.
- **Neden sorun:** Günlük uygulamanın çekirdekjest ilk denemede reklama harcanıyor.
- **Premium çözüm:** Reklam yalnızca tamamlanmış aylık özetten sonra.
- **Örnek:** `beforeNavigate` kaldır, cadence'i `onMonthSummaryComplete` bağla.

### U2 — Kritik · Ana ekran
- **Sorun:** `journal_bloc.dart:84-90` `JournalStatus.loading` var ama `home_deck_view.dart:46-51` status'a bakmıyor; `day_card.dart:280-286` boş mesajı gösteriyor. Kaydetme `home_deck.dart:586-589` sessiz false dönüyor.
- **Neden sorun:** Her soğuk açılışta veri kaybı algısı.
- **Premium çözüm:** Skeleton kart + gerçek empty state; loading iken gönder devre dışı ve açıklamalı.
- **Örnek:** 3 shimmer satır + "Anıların yükleniyor…".

### U3 — Kritik · Tüm uygulama
- **Sorun:** `JournalLanguageChanged`, `LockLanguageChanged`, `ThemeLanguageChanged` tanımlı/handler var ama hiçbir yerde `add()` edilmiyor. `_changeLanguage` (`app.dart:179-186`) sadece ağacı yeniliyor.
- **Neden sorun:** Dil değişince "kaydedildi", "yanlış PIN", kilit sayacı, ödül mesajları eski dilde kalıyor; ayrıca dialog açıkken HomeDeck dispose/recreate oluyor.
- **Premium çözüm:** Tek `AppLanguageChanged` olayı tüm BLoC'lara yayılmalı.
- **Örnek:** `context.read<JournalBloc>().add(JournalLanguageChanged(code))` vb. üçü birden.

### U4 — Yüksek · Onboarding sonrası
- **Sorun:** `day_card.dart:276-279` nudge sırasında `Opacity(0)+IgnorePointer`; süre 7.6 sn (`swipe_nudge.dart:18-20`).
- **Neden sorun:** Kullanıcı rehberi bitirince boş kart görüyor, notlarına dokunamıyor.
- **Premium çözüm:** Notlar görünür kalır, tek ok işaretçisi üstte.
- **Örnek:** `Opacity(1)` + küçük chevron overlay.

### U5 — Yüksek · Onboarding
- **Sorun:** `onboarding_modal.dart:107,503-506` metni dolduruyor; `home_deck_dialogs.dart:193-203` odağı alıyor; tek seferlik focus restore kilit açılışında tüketilmiş; `composer_bar.dart:114-120,437 autoFocus:false`.
- **Neden sorun:** Ana ilk CTA ekstra dokunma istiyor, klavye açılmıyor.
- **Premium çözüm:** CTA metni + odak + klavye tek adımda.
- **Örnek:** `_composerFocus.requestFocus()` post-frame.

### U6 — Yüksek · Ana ekran
- **Sorun:** `home_deck_dialogs.dart:4-5,37-40` ve `home_deck.dart:797-799,819-825,829-835` metin varsa Arama/Timeline/Bugün/Rastgele sessizce `return`. İpucu sadece swipe'ta (`home_deck_motion.dart:150-159`).
- **Neden sorun:** Aktif görünen butonlar çalışmıyor, nedeni açıklanmıyor.
- **Premium çözüm:** Taslak kaydet veya "Önce notu kaydet" toast'ı tutarlı şekilde.
- **Örnek:** `_guardNavigation()` tek helper, tüm entry point'lerden çağrılsın.

### U7 — Yüksek · Yedekleme
- **Sorun:** `backup_modal.dart:247-264,694-698` kısa string pop; `settings_screen.dart:171-178,239-252` 3 sn'lik 12px satır, `liveRegion` yok. `backup_strings.dart:152-160` dosya adı/konum yok.
- **Neden sorun:** Yüksek riskli işlem için en zayıf geri bildirim.
- **Premium çözüm:** Kalıcı "son işlem" kartı: dosya adı, boyut, konum, Klasörü aç/Paylaş.
- **Örnek:** `Semantics(liveRegion:true)` + `MemoriaToast` ile kalıcı aksiyon.

### U8 — Yüksek · İlk açılış (Android)
- **Sorun:** `main.dart:162-165` flag yoksa `needsMigration=true`; `legacy_migration_screen.dart:150-155` veri yoksa bile servisi çalıştırıyor, `:214-217` 600ms gecikme.
- **Neden sorun:** Yeni kullanıcıya hiç var olmamış veri için "önceki verilerin kontrol ediliyor" deniyor.
- **Premium çözüm:** `hasLegacyData()==false` ise migration ekranı hiç gösterilmesin, flag yazılsın.
- **Örnek:** `_prepare()` içinde decryptor kontrolü, yeni kullanıcı direkt onboarding.

### U9 — Yüksek · Migrasyon
- **Sorun:** `main.dart:317-320 onContinue` sadece in-memory `_migrationDone`; flag yazılmıyor. Kullanıcı "geç" dedikten sonra her açılışta ekran geri geliyor.
- **Neden sorun:** Açık ret sonrası tekrarlayan kesinti; CTA bunu söylemiyor.
- **Premium çözüm:** "Bir daha gösterme" bayrağı veya "Bu oturumda geç" açık metin.
- **Örnek:** `prefMigrationSkipped` yaz, CTA metnini buna göre değiştir.

### U10 — Yüksek · PIN
- **Sorun:** `lock_screen.dart:100-301` sadece keypad/biyometri/Unlock; PIN kurtarma yok; `lock_bloc.dart:199-211` PIN modunda cihaz kimliği fallback'i yok; Safe Mode PIN'i koruyor (`app_constants.dart:131-132`).
- **Neden sorun:** Unutulan PIN = deftere kalıcı erişimsizlik.
- **Premium çözüm:** Cihaz biometric/PIN ile "PIN'i sıfırla" akışı, yedekten geri yükleme yolu.
- **Örnek:** "PIN'i unuttum" → cihaz kimlik doğrulaması → yeni PIN.

### U11 — Yüksek · Onboarding
- **Sorun:** 7 dilde "zar/dice" metinleri (`en.dart:187-192`, `tr.dart:187-191`, `zh.dart:184-187`...) hâlâ anlatılıyor; kontrol shuffle (`composer_bar.dart:239-260`), prompt'lar `@Deprecated` (`app_strings.dart:134-143`).
- **Neden sorun:** Yeni kullanıcıya var olmayan kontrol öğretiliyor.
- **Premium çözüm:** Tüm dice copy'sini random-memory diline çevir.
- **Örnek:** "Rastgele bir anı bul" / "Find a random memory".

### U12 — Orta · Masaüstü
- **Sorun:** `home_deck_dialogs.dart:28-36` yan panel varsa `_openCalendar` sadece `ensureVisible`; chrome butonu ve kart başlığı farklı davranıyor.
- **Neden sorun:** No-op düğme, geri bildirim yok.
- **Premium çözüm:** Panel açıksa ilgili güne kaydır + görsel vurgu.
- **Örnek:** `_calendarPaneKey` hedef hücreyi `ensureVisible` + 300ms highlight.

### U13 — Orta · Zaman tüneli
- **Sorun:** `timeline_modal.dart:94-97,122-155` sadece seçili ay, ay gezinmesi yok; takvimden açılınca önce pop (`home_deck_dialogs.dart:55-58`), gömülü takvimden doğrudan üstte (`home_deck_view.dart:596`).
- **Neden sorun:** Ay karşılaştırma 4 adım.
- **Premium çözüm:** Tünel içinde ay oku.
- **Örnek:** `Row(prev, monthLabel, next)` başlıkta.

### U14 — Orta · Ayarlar
- **Sorun:** Settings zaten dialog (`home_deck_dialogs.dart:110-127`); üstüne PIN onay/prompt/süre (`settings_security_view.dart:168-179,193-205,238-248,271-285`), ödül onayı (`settings_appearance_controls.dart:113-126`), tam yedek akışı (`backup_modal.dart:41-59`).
- **Neden sorun:** 3–4 katman, back/scroll öngörülemez.
- **Premium çözüm:** Ayarlar tam sayfa route; alt akışlar tek katman.
- **Örnek:** `Navigator.push(SettingsScreen())`.

### U15 — Orta · PIN
- **Sorun:** PIN değiştirme 4 adım (`settings_security_view.dart:218-234`); kaldırma onay+doğrulama (`:236-263`); kilit ekranında otomatik gönderim yok, Unlock butonu var (`lock_screen.dart:69-74,254-291`).
- **Neden sorun:** Güvenlik akışı gereksiz tıklama üretiyor.
- **Premium çözüm:** Otomatik gönder + tek onay.
- **Örnek:** 4 hane girilince `LockPinSubmitted`.

### U16 — Orta · Takvim
- **Sorun:** `calendar_grid.dart:391-425`, `calendar_modal.dart:331` yıl seçici ±12 atlıyor; deck tek kaydırmada yıl değiştiriyor (`home_deck_motion.dart:101-105`).
- **Neden sorun:** Aynı eylem için iki model.
- **Premium çözüm:** Yıl seçiciyi kaydırmalı liste veya direkt giriş yap.
- **Örnek:** `ListWheelScrollView` / `TextField` yıl.

### U17 — Orta · Arama
- **Sorun:** `search_modal.dart:67,384-402` 60 sonluk manuel "Daha fazla"; limit açılışlar arası korunuyor; `searchLoading` (`:223`) hiç gösterilmiyor.
- **Neden sorun:** Uzun defterde tekrar tıklama.
- **Premium çözüm:** Scroll pagination + loading indicator.
- **Örnek:** `ScrollNotification` threshold.

### U18 — Orta · Not silme
- **Sorun:** `home_deck.dart:693-711` immediate delete + 6 sn Undo; `deleteConfirm` tanımlı ama kullanılmıyor; `JournalEntryRestored` completion/error yok (`journal_bloc.dart:200-227`).
- **Neden sorun:** Undo görünüp çalışmayabilir.
- **Premium çözüm:** Completion callback + hata toast.
- **Örnek:** `JournalEntryRestored(..., completion:)`.

### U19 — Orta · Not rengi
- **Sorun:** `day_entry_menu.dart:92-95` her renkte menü kapanıyor; tek geri bildirim `light()` (`home_deck.dart:670-682`).
- **Neden sorun:** Karşılaştırma/Undo yok, yanlış dokunma kalıcı.
- **Premium çözüm:** Palet açık kalır, seçim anında önizlenir.
- **Örnek:** Menü `pop` yalnızca dışarı dokununca.

### U20 — Orta · Erişilebilirlik
- **Sorun:** `deck_widgets.dart:82-90` FAB morph `reduceMotion` dinlemiyor; `settings_screen.dart:287-297` 300ms `easeInOut` sabit.
- **Neden sorun:** Hareket hassasiyeti olan kullanıcıya beklenmedik hareket.
- **Premium çözüm:** Tüm animasyonlar `motionDuration(context, ...)`.
- **Örnek:** `motionDuration(context, MemoriaGeometry.fabMorphDuration)`.

### U21 — Orta · Ayarlar
- **Sorun:** `en.dart:124-125` "Card Swipe Sound/Vibration" etiketi aslında submit, year travel, time-warp, dice feedback'i kapatıyor (`memoria_feedback.dart:32-60`).
- **Neden sorun:** Kullanıcı neyi kapattığını bilemez.
- **Premium çözüm:** "Dokunma geri bildirimi" / "Sesli geri bildirim".
- **Örnek:** 7 dilde metin güncelle.

### U22 — Orta · Geri bildirim
- **Sorun:** Takvim günü `light()`, arama `light()`, timeline `light()`, başlık `selection()`, review kabul `light()`/red `selection()`.
- **Neden sorun:** Eşdeğer kontroller farklı hissettiriyor; cihaz deneyimi yarım.
- **Premium çözüm:** Tek haptic sözlüğü: `tap=light, commit=medium, destructive=heavy, nav=selection`.
- **Örnek:** `MemoriaFeedback.of(FeedbackKind.commit)`.

### U23 — Orta · Not listesi
- **Sorun:** `day_entry_tile.dart:270-277` SelectableText pointer-down'u dışlıyor; `deck_gesture_tracker.dart:65-70` dikey handling reddediyor.
- **Neden sorun:** Metinde başlayan sürükleme hiçbir şey yapmıyor, 10px ötesinde çalışıyor.
- **Premium çözüm:** Metin seçimi ile kaydırma ayrık gesture arenası.
- **Örnek:** `GestureDetector(behavior: HitTestBehavior.deferToChild)` + long-press selection.

### U24 — Orta · Tüm metinler
- **Sorun:** note / memory / entry / record dört isim (`en.dart:40-44,86-97,114-118,147,149`); Türkçe de aynı.
- **Neden sorun:** Ürün kimliği zayıflıyor.
- **Premium çözüm:** Tek anahtar: "anı / memory".
- **Örnek:** `notesCount` → `memoriesCount`, `noEntries` → `noMemories`.

### U25 — Orta · Marka
- **Sorun:** `AppConstants.appName='Memoria Card'`, masaüstü "Memoria Cards", PDF author "Memoria Cards", "POWERED by HİLMİ" (`settings_screen.dart:493`), kilit/crash'te "Memoria".
- **Neden sorun:** Dört imza; kullanıcı hangisinin ürün adı olduğunu bilmiyor.
- **Premium çözüm:** Tek "Memoria" wordmark, kişisel imza kaldırılır.
- **Örnek:** Day One/Linear tek isim.

### U26 — Orta · Temalar
- **Sorun:** `en.dart:83-85` glass→"Ivory", sage→"Forest", blossom→"Blossom"; `:14-15` sageTheme→"Sage theme", blossomTheme→"Sakura theme"; pt'de sage iki isim.
- **Neden sorun:** Satın alma ile ayar ekranı aynı temayı farklı adlandırıyor.
- **Premium çözüm:** `AppStrings.themeLabel` tek kaynak, `ThemeTokens.label` sil.
- **Örnek:** "Sakura" / "Forest" tutarlı.

### U27 — Orta · Yedekleme
- **Sorun:** İki buton "Yedekle", restore alt yazısı "Restore" (`backup_modal.dart:741-768`, `backup_strings.dart:491-520`).
- **Neden sorun:** Şifreli/düz ayrımı kayboluyor.
- **Premium çözüm:** "Şifreli yedek" / "Düz JSON".
- **Örnek:** Bkz. B15.

### U28 — Orta · Safe Mode
- **Sorun:** `en.dart:56` "Only visual preferences were reset" diyor ama `safeModeKeys` reklam kadansı, onboarding, gün ipucu, focus mode, review state'i siliyor (`app_constants.dart:133-150`). Türkçe ödül metninde "reklam" İngilizce kalıyor (`tr.dart:19`).
- **Neden sorun:** Kullanıcı neyin sıfırlandığını bilmiyor; güven kaybı.
- **Premium çözüm:** Metin gerçek listeyi anlatmalı.
- **Örnek:** "Görsel tercihler ve rehber durumu sıfırlandı; notlar korundu."

### U29 — Orta · Ayarlar
- **Sorun:** `settings_screen.dart:171-178,239-252` durum mesajları `liveRegion` yok, 3 sn.
- **Neden sorun:** Yanlış PIN/ödül hataları erişilebilir teknolojiye gitmiyor, gözden kaçıyor.
- **Premium çözüm:** `Semantics(liveRegion:true)` + 5 sn.
- **Örnek:** `backup_modal.dart:410-413` doğru örnek.

### U30 — Orta · Kaydetme
- **Sorun:** Haptic + toast + BLoC mesajı + sadece Blossom'da 720ms checkmark (`home_deck.dart:637-638`, `journal_bloc.dart:143`, `composer_bar.dart:156-161,365`).
- **Neden sorun:** Aynı eylem temaya göre farklı kutlanıyor.
- **Premium çözüm:** Tema bağımsız tek success choreography.
- **Örnek:** Checkmark tüm temalarda, 300ms.

### U31 — Orta · Depolama hatası
- **Sorun:** `storage_error_notice.dart:91-120` sadece Retry + kurtarma kopyası; kurtarma kopyası kullanılamaz yedek ve cihaz anahtarı ister (`app_strings.dart:102,152`); içe aktarma yolu yok.
- **Neden sorun:** Okunamaz notları olan kullanıcının çıkışı yok.
- **Premium çözüm:** "Yedekten geri yükle" butonu + adımlar.
- **Örnek:** Ayarlar → Yedekleme → Geri yükle route'u.

### U32 — Orta · 5. not
- **Sorun:** `home_deck.dart:162-167` her yeni notta review kontrolü; `home_deck_review_controller.dart:37,70-83` 1.2 sn sonra modal; `review_modal.dart:30-57` Play Store açıyor.
- **Neden sorun:** Tam akışın ortasında kesinti.
- **Premium çözüm:** İlk hafta/10 not sonrası, ayarlar içinden "Destek ol".
- **Örnek:** Review isteği yalnızca oturum sonunda.

### U33 — Düşük · Mesaj kanalı
- **Sorun:** `JournalBackupExported/Imported` handler var (`journal_bloc.dart:264-322`) ama dispatch yok; tek mesaj `saved` de `home_deck_view.dart:439-449` tarafından filtreleniyor.
- **Neden sorun:** Ölü kod; olası mesaj SafeArea dışında kırpılır.
- **Premium çözüm:** Kaldır veya toast'a bağla.
- **Örnek:** `MemoriaToastHost.show(...)`.

### U34 — Düşük · Metinler
- **Sorun:** `searchLoading`, `moreMemories`, `pinInactiveStatus`, `previewEnded`, `deleteConfirm`, `sageTheme`, `blossomTheme`, `dicePrompt1..5` ölü (`app_strings.dart:70,94,96,105-109,134-143,223`).
- **Neden sorun:** Yarım kalmış ürün kararları; denetim/test yükü.
- **Premium çözüm:** Katalog temizliği.
- **Örnek:** Parite testi sayısını düşür.

### U35 — Düşük · Hatırlatıcı
- **Sorun:** `home_deck.dart:150-152 popUntil(isFirst)` açık modalı habersiz kapatıyor.
- **Neden sorun:** Bağlam kaybı.
- **Premium çözüm:** Modal varsa sadece arka plana al.
- **Örnek:** `Navigator.of(context).maybePop()` kontrolü.

### U36 — Düşük · Başlık
- **Sorun:** `home_deck_motion.dart:11-29` kontroller anında gizli, 180ms sonra geri; `deck_widgets.dart:27-44` hide 0ms, fade 380ms.
- **Neden sorun:** İptal edilen kaydırmada butonlar kısa süre ölü.
- **Premium çözüm:** Simetrik fade.
- **Örnek:** `AnimatedOpacity(duration: 120ms)` her iki yönde.

---

## 6. Premium Görünüm, Gereksiz ve Eksik Unsurlar

### P1 — Kritik · Launcher / Onboarding / Ayarlar
- **Sorun:** Dört marka (altın tüy+sinir ağı `assets/branding/memoria-launch.png`, elle çizilen `feather_icon.dart`, güvercin emoji `review_modal.dart:114-131`, "JOURNAL & NOTE" `home_deck_view.dart:644-660`) ve üç ürün adı.
- **Neden sorun:** Day One/Apple Journal/Linear tek marka, tek ses.
- **Premium çözüm:** Launch tüyü tek marka, vektör olarak dışa aktar.
- **Örnek:** `FeatherIcon` sil, emoji kaldır, `appName='Memoria'`, kişisel imza kaldır.

### P2 — Kritik · iOS ilk kare
- **Sorun:** `LaunchImage@3x.png` **68 byte boş**; `LaunchScreen.storyboard:19-22` beyaz zeminde ortalanmış; Android'de markalı drawable var (`launch_background.xml:4-8`). Flutter shell koyu (`main.dart:252-270`) → beyaz/koyu/temalı üç flaş.
- **Neden sorun:** iOS kullanıcısı uygulamayı açarken boş bir ekran görüyor; premium ölümü.
- **Premium çözüm:** Gerçek @1x/@2x/@3x launch varlığı, arka plan varsayılan tema yüzeyi `#18181D`.
- **Örnek:** `memoria-launch.png`'ten asset üret, storyboard background'i eşitle.

### P3 — Yüksek · Açılış shell
- **Sorun:** `main.dart:252-256 AppThemes.midnight` sabit, `:274` stock CircularProgressIndicator, `:283` normalize edilmemiş locale, `:289 AppStrings.tr.retry`.
- **Neden sorun:** Açık tema kullanıcısı koyu boot görüyor, İngilizce kullanıcı Türkçe "Tekrar dene" görüyor.
- **Premium çözüm:** Tema ve dil ilk frame'den önce okunsun.
- **Örnek:** `_prepare()` içinde `prefTheme`/`prefLanguage`, spinner yerine 40px nabız atan marka.

### P4 — Yüksek · Golden testler
- **Sorun:** `golden_helpers.dart:55-59` Ahem tüm TextTheme'e uygulanıyor; `:32-47` sadece navigasyon fontu yüklü → ikonlar boş kutu; `:68` animasyon kapalı; `flutter_test_config.dart:9` global. Ayarlar/onboarding/kilit/arama/takvim/tam ana ekran golden'ı yok.
- **Neden sorun:** Testler kırık görseli onaylıyor; tipografi hiç test edilmiyor.
- **Premium çözüm:** Gerçek fontlarla yükle, ikon fontunu ekle, tam ekran golden'lar.
- **Örnek:** 6 tema × 4 kritik ekran snapshot'ı.

### P5 — Yüksek · Tüm ekranlar
- **Sorun:** Dört ikon sistemi: 5 özel glyph, çizilen tüy, 138 Material ikon, emoji.
- **Neden sorun:** Tutarlı stroke/optical size yok.
- **Premium çözüm:** Tek aile.
- **Örnek:** Bkz. T4.

### P6 — Yüksek · Tüm ekranlar
- **Sorun:** Tipografi ölçeği yok (T2).
- **Neden sorun:** Ürünün sesi yok.
- **Premium çözüm:** `AppType`.
- **Örnek:** Bkz. T2.

### P7 — Yüksek · Tüm ekranlar
- **Sorun:** Blur 6–60, offset 2–25, 23 radius literal.
- **Neden sorun:** Derinlik kaosu.
- **Premium çözüm:** 3 elevation + 3 radius.
- **Örnek:** Bkz. L1/L2/R11.

### P8 — Yüksek · Tüm ekranlar
- **Sorun:** `id ==` istisnaları 12 dosyada, `-6` FAB düzeltmesi, ölü `ThemeChrome`/`ControlTokens`.
- **Neden sorun:** Token katmanı kurgu.
- **Premium çözüm:** Tema farkları veri alanı.
- **Örnek:** Bkz. R6.

### P9 — Yüksek · Toast / Menü / Onboarding
- **Sorun:** Opak yüzey arkasına blur, scrim 30/32.
- **Neden sorun:** Yapay derinlik, gereksiz GPU.
- **Premium çözüm:** Blur sadece glass.
- **Örnek:** Bkz. L3.

### P10 — Yüksek · Çöküş / Migrasyon
- **Sorun:** Ham exception + `LEGACY_*` kodları üretim ekranında; "Copy details" iki yerde (`crash_screen.dart:198-216,234-245,287-299`; `legacy_migration_screen.dart:182,198,225,258,315,382-389`).
- **Neden sorun:** Debug kokusu, support için anlamsız.
- **Premium çözüm:** Kod→yerel metin eşlemesi; tek "Tanılamayı kopyala".
- **Örnek:** `migrationReadError(code)` zaten var (`app_strings.dart:430-431`).

### P11 — Yüksek · Ana ekran
- **Sorun:** Panel başlığı + buton aynı etiket; inline mesaj + toast host (`home_deck_view.dart:439-448,489,756-808`).
- **Neden sorun:** Tek kavram üç yerde.
- **Premium çözüm:** Tek status kanalı, tek etiket.
- **Örnek:** Bkz. L4/B8.

### P12 — Orta · Boş gün
- **Sorun:** `day_card_components.dart:93-119` 88px tüy + 4 satır 17px metin, 260px kolon.
- **Neden sorun:** Marka tapınağı, eylem yok; golden'da kartın yarısını kaplıyor.
- **Premium çözüm:** 32–40px marka + tek cümle + birincil buton.
- **Örnek:** "Bugün neyi hatırlamak istersin?" + "İlk notu yaz".

### P13 — Orta · Tüm UI metinleri
- **Sorun:** "Copied! ✅", "Get Started 🚀", "A Small Favor ✨", 36px 🕰️, 26px 🕊️, ✏️ (`en.dart:23,134,157,176,198,203-207`, `timeline_modal.dart:309`, `review_modal.dart:130`, `composer_bar.dart:443`).
- **Neden sorun:** Benchmark uygulamalar arayüz ikonu olarak emoji kullanmaz.
- **Premium çözüm:** Tümünü ikon fontuna çevir.
- **Örnek:** Bkz. T5.

### P14 — Orta · Onboarding
- **Sorun:** Mini sahte kart 178×96, 9–12px yazı, blur 50–60/offset25 (`onboarding_story_graphics.dart:44-68,77-158`, `onboarding_modal.dart:191-197`).
- **Neden sorun:** Okunamayan, ucuz görünen illüstrasyon.
- **Premium çözüm:** Gerçek ölçek veya tek satırlık抽象 çizgi.
- **Örnek:** Blur ≤24, yazı ≥12, ikon ≥16.

### P15 — Orta · Kaydırma eğitimi
- **Sorun:** `swipe_nudge_overlay.dart:97-126` 64px daire + 44px el; `:148-166` dört 116px balon; `day_swipe_hint.dart:138-157` 2.6sn nabız.
- **Neden sorun:** Çizgi film; Day One tek ok + tek caption kullanır.
- **Premium çözüm:** 20px chevron + 12px tek metin.
- **Örnek:** "Gün değiştirmek için kaydır".

### P16 — Orta · Ghost yıl
- **Sorun:** 13–25px glow, 8px caption, rakam textScaler dışı (`ghost_year.dart:180-197,299-315`).
- **Neden sorun:** Neon, erişilebilirlik hatası.
- **Premium çözüm:** Glow yok, slide+fade.
- **Örnek:** Bkz. L8.

### P17 — Orta · Ana ekran arka plan
- **Sorun:** Ölü midnight blob kodu + tüm temalara yarı ekran gradyan (`memoria_blobs.dart:117-143`, `home_deck_view.dart:94,101-119`).
- **Neden sorun:** Gereksiz katman.
- **Premium çözüm:** Ambient sadece glass.
- **Örnek:** Bkz. L9.

### P18 — Orta · Ayarlar
- **Sorun:** M3 açık (`theme_tokens.dart:273`) ama `showModalBottomSheet` yok; `Switch.adaptive` + alpha track; SnackBar elevation 4, stock tooltip.
- **Neden sorun:** İki sistem bir arada.
- **Premium çözüm:** Ya tam M3 ya tam özel.
- **Örnek:** Kendi toggle ve toast bileşenini kullan.

### P19 — Orta · Tüm ekranlar
- **Sorun:** 13 süre + one-off'lar, dört curve.
- **Neden sorun:** Koreografi yok.
- **Premium çözüm:** 3 süre, 1 curve.
- **Örnek:** Bkz. L10.

### P20 — Orta · Zaman tüneli
- **Sorun:** `timeline_modal.dart:341-354` her 4. gün grubundan sonra reklam; `full_card_native_ad.dart:272 Icons.close` keskin, diğer modallar rounded.
- **Neden sorun:** Anılar arasında reklam, benchmark'larda yok.
- **Premium çözüm:** Reklam yalnızca aylık özet sonrası; ortak kapatma ikonu.
- **Örnek:** `MemoriaCloseButton`.

### P21 — Orta · Satın alma
- **Sorun:** Fiyat/fayda yok, `workspace_premium_outlined` + 12px "Buy" (`settings_purchase.dart:73-79,109-151`); kural metni UI'da (`en.dart:19`).
- **Neden sorun:** Ödeme kararı verilemiyor.
- **Premium çözüm:** Ürün kartı: ad, fiyat, 3 fayda, dolu CTA, ikincil "7 gün reklamla".
- **Örnek:** Revolut/Linear pricing card.

### P22 — Orta · Ayarlar
- **Sorun:** 7 bayrak (🇬🇧 generic English), kişisel imza, tema isimleri iki kaynak (`settings_screen.dart:331-341,492-509`, `theme_tokens.dart:565` vs `en.dart:83-85`).
- **Neden sorun:** Yerelleştirme ve marka amatörlüğü.
- **Premium çözüm:** Bayrak yerine yerel dil adı; imza kaldır; tek isim kaynağı.
- **Örnek:** "Deutsch", "English", "日本語".

### P23 — Orta · Tüm ekranlar
- **Sorun:** 4/8 yerine 3/7/14/18 boşluklar.
- **Neden sorun:** Ritim yok.
- **Premium çözüm:** 4/8 grid.
- **Örnek:** Bkz. L1.

### P24 — Düşük · Kilit ekranı
- **Sorun:** `lock_screen.dart:352-359 label:'☺'`, `:417` semantic/key bundan türetiliyor.
- **Neden sorun:** Üretimde kalmış placeholder.
- **Premium çözüm:** Açık semantic label ve id.
- **Örnek:** `Semantics(label: 'Biyometri ile aç')`.

### P25 — Düşük · Migrasyon
- **Sorun:** Pano ham `LEGACY_*`, onay "Copied! ✅" (`legacy_migration_screen.dart:382-388`, `en.dart:134`).
- **Neden sorun:** Debug kokusu, emoji.
- **Premium çözüm:** Kısa başlık + anahtar/değer satırları, emoji yok.
- **Örnek:** "Tanılama kopyalandı" + `Sebep: LEGACY_EXPORT_TIMEOUT`.

---

## 7. Android'e Özel Denetim

### A1 — Kritik · Tüm uygulama
- **Sorun:** Kodda tek `PopScope`/`WillPopScope` yok. Kilit, migrasyon, tam kart reklam, dialog yığınları geri tuşuna karşı korumasız. PRD (`memoria_flutter_prd_master.md:386`) açıkça `PopScope` istiyor.
- **Neden sorun:** Geri tuşu uygulamayı kapatıyor veya yarım migrasyon bırakıyor; Android'in en görünür konvansiyonu bozuk.
- **Premium çözüm:** Her katman `PopScope(canPop: false)` + içerik göre davranış.
- **Örnek:** Kilitte `popUntil`, dialog'ta `maybePop`, migrasyonda "Aktarım sürüyor, çıkmak istiyor musun?".

### A2 — Kritik · Manifest
- **Sorun:** `AndroidManifest.xml:18-26` `enableOnBackInvokedCallback` yok; `MainActivity.kt:8-48` callback yok; targetSdk 36.
- **Neden sorun:** Android 13+ predictive back animasyonları çalışmıyor.
- **Premium çözüm:** Manifest flag + Flutter嵌入 view ile entegre callback.
- **Örnek:** `android:enableOnBackInvokedCallback="true"`.

### A3 — Yüksek · Kilit
- **Sorun:** `lock_bloc.dart:208-211 localizedReason: _strings.biometric` → sadece "Biometrics"/"Biyometri".
- **Neden sorun:** BiometricPrompt bir gerekçe cümlesi bekler; tek kelime yarım lokalizasyon gibi.
- **Premium çözüm:** "Özel defterini açmak için yüzünü kullan".
- **Örnek:** Yeni `biometricReason` anahtarı, 7 dil.

### A4 — Yüksek · Kilit
- **Sorun:** `biometric.dart:19-25 isDeviceSupported()` cihaz PIN'i varken true; `lock_bloc.dart:206-211 biometricOnly:true`; tuş `lock_screen.dart:352-359` görünür ama `biometricsUnavailable` dönüyor.
- **Neden sorun:** Kritik güvenlik ekranında ölü kontrol.
- **Premium çözüm:** `isBiometricAvailable()` kullan, yoksa tuşu gizle veya kayıt yönlendirmesi göster.
- **Örnek:** "Biyometri ayarla" → sistem ayarları.

### A5 — Yüksek · İlk not sonrası
- **Sorun:** `journal_reminders.dart:73-88` `_permissionAttempted` önceden true, rationale kontrolü yok; `MemoriaServices.kt:43-47` raw request; reddedince geri dönüş yok, ayarlarda maddesi yok.
- **Neden sorun:** Özellik sessizce ölüyor; güven kaybı.
- **Premium çözüm:** Ön açıklama + "Ayarlarda aç" connector.
- **Örnek:** `shouldShowRequestPermissionRationale` + `AppSettings.openAppSettings()`.

### A6 — Yüksek · Hatırlatıcı
- **Sorun:** `MemoriaServices.kt:163-175` "On This Day" 11:00, günlük 18:00 sabit; UI yok.
- **Neden sorun:** Kullanıcı sabah/akşam tercihini belirleyemiyor.
- **Premium çözüm:** Ayarlar → Hatırlatıcı saati.
- **Örnek:** `TimePicker` + `scheduleAt(hour, minute)`.

### A7 — Yüksek · Launcher
- **Sorun:** `ic_launcher_foreground.png` opak kare, sanat %45; `ic_launcher.xml` ikinci solid background; `ic_launcher_round.png` kare ile aynı SHA-256.
- **Neden sorun:** Sistem maskesi kareyi kırpıyor, yuvarlak ikon diye kare dosya verilmiş.
- **Premium çözüm:** Gerçek adaptive icon: şeffaf foreground, ayrı background, ayrı round asset.
- **Örnek:** `res/mipmap-anydpi-v26/ic_launcher.xml` foreground/background ayrımı.

### A8 — Yüksek · Reklam
- **Sorun:** `full_card_ad_flow.dart:162-171,301-348` ilk yatay kaydırmayı-intercept; 2 kaydırmada tam kart (`full_card_ad_cadence.dart:151-152`), 3'te interstitial (`ad_cadence_engine.dart:101-113`); Back ile çıkılamıyor (A1).
- **Neden sorun:** "Intrusive ads" politika riski + çekirdek jest bozuk.
- **Premium çözüm:** Reklam yalnızca tamamlanmış özet sonrası, kapatma her zaman mümkün.
- **Örnek:** Bkz. U1.

### A9 — Orta · Bildirim kanalı
- **Sorun:** `MemoriaServices.kt:188-196` kanal ilk `deliver()` içinde oluşuyor, açıklama yok, iki tür için tek kanal; kilit ekranı body'sinde `contentIntent` yok.
- **Neden sorun:** Kullanıcı önem seviyesini önceden ayarlayamaz, bildirime dokunmak bir şey yapmaz.
- **Premium çözüm:** Kanallar uygulama başında, ayrı "Günlük" ve "Geçmiş yıl", `contentIntent` zorunlu.
- **Örnek:** `NotificationChannel(...IMPORTANCE_DEFAULT).description = ...`.

### A10 — Orta · Splash
- **Sorun:** `values-v31/styles.xml:3-7 windowSplashScreenAnimatedIcon = @mipmap/ic_launcher` (opak square XML), iconBackgroundColor yok; API<31'de 144dp logo (`launch_background.xml:4-8`).
- **Neden sorun:** OS sürümüne göre kimlik değişiyor.
- **Premium çözüm:** Ayrı vektör splash ikonu, tema arka planı, `postSplashScreenTheme`.
- **Örnek:** `windowSplashScreenBackground = #18181D`.

### A11 — Orta · Açılış
- **Sorun:** `values/styles.xml:15-16` ve `values-night/styles.xml:9-11 NormalTheme = ?android:colorBackground` (gündüz açık), Dart kabuğu koyu; status/navigation bar ayarı yok (`app.dart:206-218` geç uygulanıyor, startup shell'de yok).
- **Neden sorun:** Gündüz cihazda beyaz flaş, görünmez durum ikonları.
- **Premium çözüm:** `windowLightStatusBar=false`, splash ve NormalTheme aynı koyu.
- **Örnek:** `AnnotatedRegion` her shell'e.

### A12 — Orta · Dil
- **Sorun:** `AndroidManifest.xml:13` label sabit "Memoria Card"; `values/strings.xml` yok, `localeConfig` yok, `LocaleManager.setApplicationLocales` yok.
- **Neden sorun:** Uygulama içi dil değişince launcher adı ve bildirim kanalı ("Memoria", Kotlin) sistem dilinde kalıyor.
- **Premium çözüm:** Per-app locale API + `strings.xml`.
- **Örnek:** `LocaleManager.setApplicationLocales(LocaleListCompat.forLanguageTag(code))`.

### A13 — Yüksek · Çöküş
- **Sorun:** `crash_screen.dart:195-217` ham exception, `:219-267` 2000 karakter stack, `global_error_handler.dart:57-63` Türkçe log başlığı.
- **Neden sorun:** Play Store yorumlarına screenshot olur; debug kokusu.
- **Premium çözüm:** Bkz. P10 + debug-only sheet.
- **Örnek:** `kDebugMode ? rawStack : humanMessage`.

### A14 — Yüksek · Migrasyon
- **Sorun:** `tr.dart:215-216 "sadece bir an"`; gerçekte `legacy_migration_screen.dart:165-191` iki origin, `:254-260` 90 sn packet timeout, progress/cancel yok, sonsuz shimmer `:726-775`.
- **Neden sorun:** Dakikalarca bekleyen kullanıcı uygulamayı öldürüyor — tam da kaçınılması gereken.
- **Premium çözüm:** Gerçek ilerleme (2/2 origin), geçen süre, iptal butonu, dürüst metin.
- **Örnek:** "Eski veriler aktarılıyor (1/2)… İptal".

### A15 — Yüksek · Migrasyon
- **Sorun:** `legacy_migration_screen.dart:414-465` PopScope yok; `_start()` generation counter ile dispose'da işi bırakıyor.
- **Neden sorun:** Tek geri tuşu tek seferlik aktarımı öldürüyor, yarı staging bırakıyor.
- **Premium çözüm:** Bkz. A1 + "devam eden aktarım" dialog'u.
- **Örnek:** `PopScope(onPopInvoked: (didPop) => _confirmExit())`.

### A16 — Yüksek · Migrasyon
- **Sorun:** `legacy_web_export.dart:127-133` PIN çakışması sessizce HTTPS lehine; `legacy_migration_service.dart:302-325,348-351` secure store'a yazıp lock mode'u pin yapıyor; UI'da bildirim yok.
- **Neden sorun:** Kullanıcı diğer origin'in PIN'ini hatırlıyorsa yeni deftere giremiyor, seçim hakkı yok.
- **Premium çözüm:** Çakışma görünür; kullanıcı PIN'i seçsin veya transport sonrası değiştirsin.
- **Örnek:** "İki eski kaynakta farklı PIN var. HTTPS sürümünü kullandık. Değiştirmek ister misin?"

### A17 — Orta · Migrasyon
- **Sorun:** `main.dart:317-320 onContinue` flag yazmıyor; CTA "Uygulamaya geç ve yedeği içe aktar" `(tr.dart:214)` bunu söylemiyor.
- **Neden sorun:** Her açılışta tekrar.
- **Premium çözüm:** Bkz. U9.

### A18 — Orta · Migrasyon
- **Sorun:** `tr.dart:213` / `en.dart:213` "kurtarma desteği alın" diyor ama URL/e-posta/FAQ yok.
- **Neden sorun:** En kaygılı ekranda çıkmaz sokak.
- **Premium çözüm:** Gerçek destek bağlantısı veya uygulama içi yardım.
- **Örnek:** "Destek" butonu → mailto / help sayfası.

### A19 — Orta · Migrasyon
- **Sorun:** `legacy_migration_screen.dart:82,118-124` `_strings` başlangıçta `AppLocale.fallback` (Türkçe); `main.dart:170-176` sistem dilini varsayılan yapıyor.
- **Neden sorun:** İlk açılışta Türkçe migrasyon, ardından İngilizce ana uygulama.
- **Premium çözüm:** Dil tercihi okunana kadar boş/loading göster veya sistem dilini başlangıç değeri yap.
- **Örnek:** `_strings = AppStrings(_language ?? platformLang)`.

### A20 — Orta · Modallar
- **Sorun:** `theme_tokens.dart:273 useMaterial3:true`, `:420-434 BottomSheetThemeData` var ama `showModalBottomSheet` hiç kullanılmıyor; `app_dialog.dart:18-33,96-105` tüm panelleri `Alignment.topCenter` + blur yapıyor.
- **Neden sorun:** Android'de React portu gibi; timeline/takvim/review/ayarlar üste çakılı.
- **Premium çözüm:** Android'de bottom sheet, iOS'ta sheet.
- **Örnek:** `showModalBottomSheet` + `isScrollControlled: true`.

### A21 — Orta · Geri bildirim
- **Sorun:** Özel `MemoriaToastHost` (`memoria_toast.dart:113-118`) + üç yerde `ScaffoldMessenger` (`home_deck.dart:786-787`, `settings_appearance_controls.dart:131-134`, `legacy_migration_screen.dart:386-389`).
- **Neden sorun:** Aynı mesaj iki biçim/süre/kapatma davranışı.
- **Premium çözüm:** Tek kanal.
- **Örnek:** Tümünü `MemoriaToastHost.show` yap.

### A22 — Düşük · FAB / Biyometri
- **Sorun:** `deck_widgets.dart:48-58,196-199` MorphFab mutlak konumlu + Tooltip (mouse pattern); `lock_screen.dart:352-359 '☺'` semantic label.
- **Neden sorun:** Dokunmatik Android'de tooltip, placeholder label.
- **Premium çözüm:** Material FAB veya tooltip'siz uzun basma; açık semantic.
- **Örnek:** Bkz. P24.

### A23 — Orta · UMP
- **Sorun:** `main.dart:243-248 ads.initialize()` post-frame; `ad_repository_impl.dart:75-83` ilk açılışta form; `ad_consent_controller.dart:27-29 tagForUnderAgeOfConsent:false` sabit; uygulama bağlam açıklaması yok.
- **Neden sorun:** Üçüncü taraf form habersiz çıkıyor; güven framing'i yok.
- **Premium çözüm:** Kısa uygulama içi açıklama + then UMP.
- **Örnek:** "Reklamları kişiselleştirmek için izin soracağız" kartı.

### A24 — Düşük · Metinler
- **Sorun:** `tr.dart:130 / en.dart:130 "%100 Çevrimdı & Şifreli"` ama ilk açılışta AdMob/UMP/Billing ağ isteği; `AndroidManifest.xml:17 allowBackup=false` ile "kolay yedek" (`en.dart:197`) çelişiyor.
- **Neden sorun:** Veri güvenliği beyanı yanıltıcı; mağaza incelemesinde soru işareti.
- **Premium çözüm:** "Notların cihazında şifreli saklanır; reklam ve satın alma için internet gerekir."
- **Örnek:** Play Store Data Safety formuyla aynı dili kullan.

### A25 — Düşük · Native ad
- **Sorun:** `MemoriaNativeAdFactory.kt:34-40` customOptions yoksa açık tema hex + Türkçe "Kapat"; `:70-107` 10.5sp rozet.
- **Neden sorun:** Türkçe olmayan kullanıcı/theme'da yabancı metin; M3 dinamik renk yok.
- **Premium çözüm:** Renkleri temadan, metni localization'dan al.
- **Örnek:** `context.getString(R.string.close)`.

### A26 — Orta · Tema / Sistem çubukları
- **Sorun:** `app.dart:206-218 SystemUiOverlayStyle` yalnızca Flutter çizdikten sonra; startup shell ve crash screen'de `AnnotatedRegion` yok; `windowLightStatusBar`/`windowLightNavigationBar` hiçbir style'da yok.
- **Neden sorun:** Status bar ikon rengi tema ile uyuşmuyor; özellikle açık temada okunamaz.
- **Premium çözüm:** Her shell `AnnotatedRegion<SystemUiOverlayStyle>`.
- **Örnek:** `AnnotatedRegion(value: t.systemUiOverlayStyle, child: ...)`.

---

## 8. Puanlar ve Gerekçe

| Kategori | Puan | Gerekçe |
|---|---:|---|
| Renk Sistemi | **42/100** | Ölçülebilir WCAG ihlalleri (R1–R4), dört kaynaklı token katmanı (R9), görünmez kontroller (R3/R4), ücretli tema kendi yüzeyinde okunamıyor (R1/R5). |
| Tipografi | **38/100** | Ölçek yok (T2), 8–9px metin (T6/T7), %200 kırpma (T1), dört ikon dili + emoji (T4/T5), golden'lar yazıyı çubuk yapıyor (P4). |
| Yerleşim | **46/100** | 4/8 ritmi yok (L1), 23 radius (L2), 34dp takvim (B1), 560px/15px okuma (B11), yarı ekran ölü alan (L6), sihirli sabitler (B21/B26/B35). |
| UI Kalitesi | **44/100** | İşçilik var ama derinlik/ikon/kapatma/gölge dilleri parçalı; ham hata kodları ve debug ekranlar üretimde (P10/A13/A25). |
| UX Kalitesi | **39/100** | Reklam ilk jesti çalıyor (U1), loading yok (U2), dil yarı değişiyor (U3), PIN kurtarma yok (U10), migrasyon tekrarlıyor (U9), modal yığınları (U14). |
| Premium Görünüm | **31/100** | Dört marka/üç isim (P1), boş iOS launch (P2), emoji ikonlar (P13), çizgi film eğitimi (P15), fiyatsız satın alma (P21), anılar arası reklam (P20). |

---

## 9. Mağaza Kararı

**Soru:** Bu uygulama App Store veya Microsoft Store'da premium bir ücretli uygulama görünümü veriyor mu?

**Cevap: Hayır.**

Mühendislik tarafı güçlü — 496 test, %81 kapsam, yedi dil, şifreli yedek, güvenli PIN depolama, çok platformlu CI, 16 KB hizalama. Bu seviye çoğu bağımsız uygulamada yok. Ancak premium algı; kullanıcının her adımında "biri bunu tasarlamış" hissine dayanır. Burada ise 21 font boyutu, dört ikon dili, iki gölge lehçesi, üç ürün adı, 1.04:1 kontrol sınırı, ham `LEGACY_*` kodları ve 68 byte'lık iOS launch görseli var. Bunlar premium değil, **teslim edilmemiş** sinyallerdir.

**App Store:** Kilit ekranında kurtarma yok (U10), bildirim izni reddedince sessiz ölüm (A5), UMP habersiz çıkıyor (A23), "%100 çevrimdı" iddiası ağ isteğiyle çelişiyor (A24) — red veya açıklama eksikliği gerekçesi olabilir. iOS ilk karesi boş beyaz (P2), incelemeyi yapan ilk izlenim budur.

**Play Store:** Tam kart reklam ilk kaydırmayı engelliyor ve Back ile kapatılamıyor (U1/A1/A8) — "intrusive ads" ve "unexpected behavior" riski. Predictive back kapalı (A2), launcher ikonu kare (A7), çöküş ekranı stack trace gösteriyor (A13).

**Microsoft Store:** Eski MSIX sürümünün daha olgun bir masaüstü görünümü vardı. Yeni Flutter arayüzü üç panelli düzeni ve Focus modunu geri kazandırdı; ancak renk/tipografi/ikon dili eski görünümün yanında hâlâ amatör kalıyor.

**Ücretli olma iddiası:** Satın alma ekranı fiyat, fayda ve güven veren bir ürün kartı değil; 12px çıplak "Buy" butonu. Kullanıcı ödeme kararını bu ekrana bakarak veriyor — şu anki cevap **hayır**.

**Minimum premium yol haritası (öncelik sırası):**

1. Back yönetimi + predictive back + ilk kaydırmanın reklamdan korunması (A1, A2, U1, A8).
2. Renk kontrastları ve token tek kaynağı; 6 tema × 6 yüzey CI testi (R1–R9).
3. Tipografi ölçeği + tek ikon ailesi + emoji'nin arayüzden kaldırılması (T2, T4, T5, P13).
4. Loading/skeleton, dil olayının tüm BLoC'lara yayılması, PIN kurtarma, migrasyonun "bir kez" davranışı (U2, U3, U10, U9).
5. Marka tekliği: tek tüy, gerçek iOS launch varlığı, tek ürün adı, kişisel imzanın kaldırılması (P1, P2, U25).
6. Yedek/satın alma ekranlarını ürün kartına dönüştürme; ham kodları yerelleştirilmiş tanılamaya çevirme (U7, P21, P10).

**Son cümle:** Bu, bugün bir *Premium Journal* değil; *çok iyi mühendislik yapılmış bir MVP'nin geçiş sürümü* görünümündedir. Bu hâliyle ücretli etiketle yayınlanırsa ilk yorumlar büyük olasılıkla "güzel çalışıyor ama biraz ham, tutarsız, reklamlar rahatsız ediyor" olur — bu da premium bir ürünün aldığı yorumlar değildir.
