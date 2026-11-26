# Memoria v120 → Flutter parity sözleşmesi

> 21.11.2026 referans doğrulaması: `published_v120_reference.json` içindeki
> AAB manifesti **120 / 12.0.0 / API 36** olarak doğrudan okundu. Aynı
> klasördeki APK **105**'tir ve yayın referansı olarak kullanılmaz. Verilen
> Android web çıktısının 24 dosyası AAB ile hash bazında eşleşti.
>
> Bu belge hedef sözleşmedir. 21.11.2026 kod düzenlemesinde iki origin,
> tekrar güvenli geçiş, PIN/tercih/hak aktarımı, sade not, canlı önizleme,
> ses, yerel bildirim ve Android PDF kaydetme karşılıkları eklendi.
> Kullanıcı talebiyle bu düzenlemeler test/analyze/build/Run edilmedi.
> Piksel eşitliği ve gerçek Play güncellemesi henüz doğrulanmış değildir.

Bu dosya, Flutter yeniden yazımının **değiştirilemez davranış sözleşmesidir**.
Kaynak kodu yeniden düzenlerken bu maddeler korunur; PRD/eskiden kalmış
 dokümanlar çeliştiğinde yayımlanmış uygulama çıktısı kazanır.

## 1. Authority (tek doğru kaynak)

| Alan | Authority |
|---|---|
| Görsel, metin, etkileşim | `index-C9dYWbyD.js`, `index-BP_YIPo4.css` (AAB çıktısı) |
| Hook davranışı | Vite `src/hooks/*` — **salt okunur**, asla değiştirilmez |
| Flutter uygulaması | `C:\Users\benhi\OneDrive\Desktop\memoria_flutter` |

Vite kaynak klasörüne yazılmaz, build alınmaz, çalıştırılmaz. Yalnızca referans
olarak okunur.

## 2. Kimlikler ve sabitler

- Tema ID’leri: `light`, `sage`, `dim`, `midnight`, `glass`, `blossom`
- SKU’lar: `theme_adacayi`, `theme_sakura`
- Reward ID’leri: `memoria_sage_reward_until_v1`, `memoria_blossom_reward_until_v1`
- Diller: `tr`, `en`, `de`, `ja`, `ko`, `zh`, `pt`
- Native factory: `memoria_native_ad` (Kotlin `MemoriaNativeAdFactory`)
- Reklam ID’leri: `homeNative .../9169034615`, `feedNative .../8100661842`,
  `interstitial .../8612431220`, `rewarded .../5714813254`
- Flutter/Dart uyumluluğu: `Color.withOpacity`, `Matrix4..translate/..scale`;
  `withValues` ve `translateByDouble` kullanılmaz.

## 3. Etkileşim politikası

`domain/services/interaction_policy.dart` tek karar kaynağıdır:

- **Tam kart reklam engeli** = nudge aktif || kilitli || açık modal || kayıt sürüyor || fotoğraf seçiliyor.
  Besteci odağı, bekleyen görsel, düzenleme ve metin **reklamı engellemez**;
  bunlar yalnızca değerlendirme isteğini engeller.
- **Yerel reklam ön yüklemesi** `blocked` bayrağına bakmaz (Vite
  `canPreloadNative`); `blocked` yalnızca gösterim/gezinmeyi yönetir.
- **Değerlendirme engeli** = yukarıdakiler + besteci odağı/metin/görsel/
  düzenleme.

Bu ayrım, açılışta otomatik odak yüzünden native reklamın hiç yüklenmemesi
hatasına karşı unit test ile korunur.

## 4. Tam kart reklam akışı

- Kadans `version: 2`, ilk gösterim 3. yatay yeni-gün ziyareti, tekrar 5,
  `maxVisitedDates=10000`, 50 dk önbellek, 15 sn warmup.
- Kurulum nezaketi 24 saat (`memoria_installed_at`).
- `presented` uygulama sinyalidir, SDK impression’ı değildir.
- Kapatma: yalnızca engel yoksa ve güncel tarih hâlâ `flow.from` ise işlenir.
- Gesture: yukarı/aşağı = ±1 yıl; ileri/aynı yön = `flow.to`; ters yön =
  `flow.from`.

### 4.1 Kart kaydırma yönlendirmesi

- Yatay: sola = ertesi gün, sağa = önceki gün. Gün geçişi `PageView` üzerinden
  yapılır; tam kart reklamı hazırsa yatay niyet önce reklam akışına gider.
- Dikey: yukarı = aynı tarihte gelecek yıl, aşağı = aynı tarihte geçen yıl.
- Not listesi yalnızca **o yönde gerçekten kaydırılabiliyorsa** dikey hareketi
  yer. İçerik sığıyorsa ya da liste ilgili sınırdayken dikey kaydırma yılı
  değiştirir (Vite `useCardSwiper` `.entries-container` sınır kontrolü).
- Eksen ayrımı 8 px, kart geçişi 55 px eşiğiyle yapılır.

## 5. Swipe nudge

- Rehber ziyareti başına bir hak; `setOnboardingOpen(true)` sıfırlar.
- `requestNudge()` rehber kapanırken çağrılır; hareket azaltma hakkı tüketir
  ama animasyon oynatmaz.
- 900 ms gecikme, 7600 ms görünürlük.
- Kart ofsetleri: sağ 12–16%, sol 34–38%, yukarı 59–63%, aşağı 81–85%.
- El opaklığı: 6–19 / 29–41 / 54–66 / 76–91%.
- Hayalet yıl açılımları: gelecek 59–63%, geçmiş 81–85%.
- Pointer/touch, görünürlük, odak, kilit ve hareket azaltma ipucunu kapatır;
  kaydırmanın kendisi engellenmez.

## 6. Zaman çizelgesi, değerlendirme, yedekleme, kilit

- Timeline: 4 grubun altındaysa son grubun ardına; aksi hâlde 3., 7., …
  gruplardan sonra reklam. `adBuilder` 0 tabanlı group index alır.
- Değerlendirme: 5. yeni not + 1200 ms; kabul/ret/arka plan/Escape `done`
  işaretler; kabul Play Store paketini açar.
- Yedekleme: 100 MiB; envelope `memoria-encrypted`, `version:1`,
  AES-256-GCM, PBKDF2-SHA256, 600000 iterasyon, 16 B salt, 12 B IV,
  16 B MAC; AAD `memoria-encrypted:v1:AES-256-GCM:PBKDF2-SHA256:600000`.
  Backup parolası PIN’den ayrıdır; restore mevcut notları silmez.
- Kilit: `off`/`device`/`pin`; PIN, `device` veya `off` geçişinde korunur.
- Z-order: ghostYear 49 → fullCardAd 50 → navigation 60 → daySwipeHint 61 →
  modal 10000 → onboarding 10010 → nestedDialog 10020 → menuBackdrop 10030 →
  menu 10031 → lightbox 10040 → toast 10050 → storageNotice 10060 → pin 10070
  → loadingShield 10071 → nudge hand 120.

## 7. Takvim PDF dışa aktarma

- Authority: `exportJournal-DEOm-xie.js` (`exportJournal('pdf', ...)`) ve
  `index-C9dYWbyD.js` içindeki `handleDownloadPdf`.
- Görüntülenen ayın `YYYY-MM-` öneki `CalendarPdfExportCallback` ile iletilir;
  yalnızca o aya ait dolu günler PDF’e girer.
- Dosya adı `memoria_notlar_YYYY-MM_yyyyMMdd.pdf`; A4 dikey, koyu zemin ve
  altın vurgu. Gün başlıkları 7 dilde `formatEntryDate` kurallarını izler.
- `PdfExportService.exportMonth` `true` (paylaşıldı), `false` (kullanıcı iptal
  etti) döner; gerçek hatalar exception’dır. İptalde modal açık kalır, hata
  gösterilmez ve `completedExport` interstitial fırsatı oluşmaz.
- Başarıda modal kapanır ve `onInterstitialAction()` çağrılır.
- `pdf` + `printing` bağımlılıkları bu yüzden korunur; `NoOpPdfExportService`
  test/safe-mode varsayılanıdır, üretimde `PrintingPdfExportService` kullanılır.
- Android API 29+ PDF doğrudan Downloads/Memoria içine MediaStore pending
  kaydıyla yazılır; hata olursa yarım dosya silinir. API 24–28 sistem dosya
  kaydetme penceresini kullanır; iptal false döner. Diğer platformlarda
  Printing paylaşımı sürer. Android davranışı cihazda doğrulanmayı bekler.

### 7.1 Takvim gezinme sözleşmesi — 25.11.2026

- **Yalnızca iki gezinme düzeyi:** ay = sol/sağ ok + yatay kaydırma
  (dokunma 38 px, fare 40 px, `absX > absY * 1.2`); yıl = ay başlığına
  dokunarak açılan 12 yıllık ızgara.
- **Dikey kaydırma yıl değiştirmez.** Vite `CalendarModal.jsx`'teki yukarı/
  aşağı kaydırma ile yıl geçişi kaldırıldı; `calendar_hint` / `calendarHint`
  ipucu metni ve `calendar_nav_hint` key'i 7 dilden silindi
  (`AppStrings` anahtar sayısı 206 → 205).
- **Başlık chevronu (`calendar_title_chevron`) her iki modda görünür** ve
  yıl seçicisinin tek görsel işaretidir; yalnız `embedded` modda gösterilen
  eski koşul kaldırıldı.
- Kaldırılanlar: `CalendarModal._shiftYear`, `_handlePointerUp` dikey dalı,
  `_PointerStart` Y ekseni eşikleri (45 px) ve 220 ms dokunma bastırma
  sözleşmesi **yatay kaydırma için korunur** (bastırma mantığı değişmedi).
- Ana ekran kart sahnesinin dikey hayalet yıl geçişi
  (`deck_gesture_tracker`, `deck_prev_year` / `deck_next_year`, `_shiftYear`
  çağrıları §9) **bu değişiklikten etkilenmez**.
- Doğrulama: `calendar_modal_parity_test.dart` — dikey kaydırma artık hiçbir
  şeyi değiştirmez, chevron her iki modda görünür, `calendar_nav_hint`
  yoktur; `i18n_parity_test.dart` 205 anahtar bekler.

## 8. Saf sunum yardımcıları

- `presentation/utils/deck_page_math.dart`: `PageView` indeksi ↔ `dateKey`
  dönüşümü (taban `100000`).
- `presentation/utils/deck_gesture_tracker.dart`: ipucu kapatma, tam kart
  intercept ve dikey yıl kaydırma için tek pointer durum makinesi.
- `domain/services/interaction_policy.dart`: reklam/değerlendirme kapıları.
- `app/app_dependencies.dart` + `app_dependency_scope.dart`: tipli, immutable
  bağımlılık paketi; `pdfExport` da buradan sağlanır.

## 9. Yerleşim kompaktlığı

- `core/constants/memoria_geometry.dart` yalnızca belge değil, gün kartı,
  besteci, nav, FAB ve modal geometrisinin **tek uygulanan kaynağıdır**.
  Widget'lara yeni sabit sayı eklenmeden önce buraya eklenir.
- Gün kartının dış padding'i yoktur. Nav overlay'i `top: 5`, yatay `16`;
  tarih bloğu `48 / 20 / 14`; liste `8 / 20 / 4` kullanır. Web'deki `72px`
  alt liste payı, Flutter bestecisi ayrı bir widget olduğu için **kullanılmaz**
  (çift boşluk önlenir).
- `PageView` item padding'i sıfırdır; `viewportFraction` zaten
  `min(380px, 92vw)` uygular. Hayalet gün `edge` matematiğine dokunulmaz.
- Yıl göstergeleri 22px yüksekliğindedir; akışta dikey padding yoktur.
  `deck_prev_year` / `deck_next_year` key'leri ve `_shiftYear` çağrıları korunur.
- `morph_fab_today` gün sahnesi `Stack` içinde `right: 15 / bottom: 8` ile
  mutlak konumludur; akışta satır kaplamaz. Farklı bir tarihe geçildiğinde
  `94px` genişlikte açılır (`BUGÜN` / `DÖN`), `2200ms` sonra `40px`'e küçülür;
  `0.42s cubic-bezier(0.34, 1.56, 0.64, 1)` morph eğrisi ve imleçte açık kalma
  davranışı yayınlanan JS ile aynıdır. Tarih değişimi döngüyü yeniden başlatır.
- Gün kartı kaydırma ipucu (`.day-swipe-preview-hint`) `inset-inline:
  ((100% - cardWidth) / 2 + 12px)`, `bottom: 47px`, iki eşit grid kolonu ve
  `clamp(8px, 3vw, 16px)` boşluk kullanır. Ok grubu iki `28px` okun `-12px`
  örtüşmesiyle `44px`'tir; ok–metin boşluğu `4px`, iki metin satırı arası `1px`,
  yazı boyutu `clamp(10px, 2.9vw, 12px)` ve `white-space: nowrap` uygulanır.
  Sağ ok grubunda ek kaydırma yoktur; `day_swipe_hint` key'i ve kaydırmayı
  kalıcı kapatma davranışı korunur.
- Besteci `12 / 3 / (safeBottom + 7) / 12` padding, `18/14` kapsül iç padding'i
  ve metin–ataş arasında `6px` boşluk kullanır. `SafeArea(bottom: false)` ile
  çift safe-area sayımı önlenir.
- `composer_dice` yazmaya teşvik edici prompt'ları metin alanına **yazmaz**.
  Vite `H` / `Hn` / `Bn` akışı gibi haptic + `600ms` zar animasyonuyla tüm
  günleri yükler, son seçilen `entry.id`'yi mümkünse dışlayıp rastgele bir
  girdi seçer, tarihine atlar ve notu `7sn` vurgular. Boş depoda `emptyText`
  (info), yükleme hatasında `loadError` (error) toast'ı gösterilir;
  `dicePrompts` anahtarları uyumluluk için korunur.
- Boş durum metni odaklıyken `16/500/max260/1.5`, odaksızken
  `14/500/max240/1.45` stillerini kullanır.
- Zaman çizelgesi modalı üst hizalı, takvim modalı merkezî kalır. Tüm kapatma
  butonlarının dokunma alanı `48×48`'dir; görsel ikon boyutları değişmez.
- Bu refactor `jumpToPage` kadans düzeltmesini, reklam kapılarını, swipe
  yönlerini, modal barrier gesture'ını ve `deck_* / composer_* / full_card_* /
  timeline_modal_ad_*` key'lerini değiştirmez.

### 9.1 Hayalet gün/yıl premium katmanı — 25.11.2026

Kapsam: **1. ve 2. katman** uygulandı; 3. katman (hayalet güne dokunma,
yıl bandı hairline) parite sözleşmesi gerektirdiği için bilinçli olarak
ertelendi.

Değişenler:
- `GhostDayIndicator` (gün) ve `GhostYear` (yıl) odometre yuvarlanmasına
  geçti: gün/yıl sayısı değişince çıkan içerik yukarı kayarak söner, giren
  içerik alttan gelir. Süre `MemoriaGeometry.ghostRoll` (320 ms), stagger
  `ghostRollLag` (.18 — geçmiş/sol önce, gelecek/sağ sonra), kayma
  `ghostRollSlide` (12 px). `reduceMotion` açıkken içerik anında değişir,
  yuvarlanma çizilmez (`motionDuration` + `didUpdateWidget` kapısı).
- Kenar fade maskesi: `ShaderMask` + `BlendMode.dstIn`, dış kenar
  `ghostFadeOuter` (.30) oranında saydamlığa iner; yön `fadeTowardRight`
  ile sağ göstergede dış kenar sağ, solda soldur.
- Hafta sonu etiketi `t.highlight` tonuna geçer (takvimle aynı renk dili);
  ay sınırında (`monthContext`) etiket hafta günü yerine
  `DateLabels.monthAbbrev` kısaltmasıdır.
- Sürükleme vurgusu: `_animatedGhostDay` `builder(context, highlight)`
  imzasıyla ilerleme oranını (0..1) hayalet sayısına taşır; sayı
  `Color.lerp(ghostNum, t.highlight, ·ghostDragTint)` ile tonlanır ve
  `ghostDragGlow` (12 px) glow kazanır. Ölçek/konum/fade davranışı değişmez.
- Pasif hayalet gün rakamı `ghostPassiveBlur` (1.3 px) focus-dışı çizilir;
  aynı `highlight` 0→1 ilerlemesi blur'u 0'a indirir ve sayı netleşir.
  `reduceMotion` altında blur hiç uygulanmaz; opaklık, kenar fade maskesi,
  ölçek/konum ve `IgnorePointer` davranışı değişmez.
- Hayalet yıl bantları gerçek sürüklemeye bağlı küçük bir tarih caption'ı
  gösterir: üst bant `dy > 0`, alt bant `dy < 0` yönünde tepki verir;
  caption `ghostYearCaptionStart` (12 px) ile `ghostYearCaptionFull`
  (36 px) arasında fade-in yapar ve **büyümeden önce** görünür. Alt bantta
  caption yılın üstünde, üst bantta yılın altındadır. Metin
  `HomeDeckLayout.yearDateLabel` çıktısıdır (ör. `25 Kasım`), 8 px ile çizilir.
  Yıl + caption birlikte, yan hayalet günlerle aynı dilde
  `ghostYearGrowthStart` (24 px) → `ghostYearGrowthFull` (72 px) aralığında
  `ghostYearDragScale` (.25) kadar büyür; pasif yıl yazı boyutu
  `ghostYearFontSize` (15 px) ile daha sakin okunur. Nudge
  `revealDateLabel` crossfade'i korunur ve aktifken caption bastırılır.
  `GhostYear.bandHeight` 22 px, hit alanı 44 dp ve `ghost_year_band` /
  `ghost_year_hit_area` key'leri değişmez.
- Anı göstergesi takvim `_countIndicator` diliyle çizilir: 1 nokta, 2
  nokta, ≥4 `✦` (`deck_ghost_memory` key'i).
- Kompakt mod (`gutter < 40`) artık yalnız sayı yerine sayı + küçük etiket
  (`ghostCompactLabelSize` 9) + anı göstergesi gösterir.
- Tüm rakamlar `FontFeature.tabularFigures()` ile sabit genişlikte kalır.

Değişmeyenler (parite):
- `edge` / `ghostWidth` yatay matematiği, `deck_ghost_previous_day` /
  `deck_ghost_next_day` / `deck_prev_year` / `deck_next_year` /
  `ghost_year_band` / `ghost_year_hit_area` key'leri, `GhostYear.bandHeight`
  ve bant yüksekliği 22 px.
- Hayalet göstergeler `IgnorePointer` ile kalır (dokunma Katman 3).
- Hayalet opaklıkları: açık tema 0.60, koyu tema 0.55.
- `_shiftYear` çağrıları, swipe nudge penceresi (59-63% / 81-85%) ve
  kontrol görünürlük sayacı.

Test notu: `home_deck_test.dart` "kaydırmada çapraz göstergeler" testi,
odometre animasyonunun 180 ms'lik kontrol geri dönüş sayacını erken
ateşlemesi nedeniyle ayrı pompalara alındı (`pump()` + `pump(400ms)` +
100/100 + `pumpAndSettle`). Premium kapsam `test/widget/ghost_premium_test.dart`
ile (13 test), `test/unit/ghost_year_caption_test.dart` ve
`date_labels_test.dart` `monthAbbrev` testi ile doğrulanır.

### 9.2 Açılış kilit kapısı — 25.11.2026

Açılışta PIN ekranı yalnızca **kesinleşmiş** bir kilit modu varsa çizilir:

- `LockBloc` hâlâ `unknown` iken `LockGate` özel içeriği gizler ama PIN
  tuş takımı veya doğrulama yazısı göstermez; yalnızca uygulama arka planı
  renginde sessiz `lock_gate_checking` ekranı çizilir. `LockStrings.lockChecking`
  bu kapıda kullanılmaz.
- `initialize()` / `hasPin()` / `remainingLockout()` hata verirse durum
  `LockStatus.initFailed` olur; `lock_gate_init_failed` ekranı hata mesajı ve
  `lock_gate_retry` düğmesiyle gösterilir. İçerik yine gizli kalır; hata
  durumunda asla PIN istenmez.
- Retry, `LockAppStarted` olayını yeniden gönderir; başarılı olursa `mode`
  `off` ise içerik açılır, `pin`/`device` ise mevcut kilit ekranı devreye girer.
- `LockAppResumed` sırasındaki bir okuma hatası da aynı `initFailed` kapısına
  yönlendirilir; mod `off` iken arka plandan dönüşte yanlışlıkla PIN ekranı
  açılmaz.
- Yanlış PIN ve biyometri hataları kilit ekranı üzerinde kalır; `error` alanı
  tek başına PIN ekranını seçmek için kullanılmaz.

Değişmeyenler: `LockMode` değerleri (`off`/`device`/`pin`), eski kurulumda
mod yoksa PIN hash’inin `pin` modu sayılması, `memoria_lock_mode` /
`diary_pin_hash` anahtarları, `LockGate` lifecycle gizleme davranışı ve
`lock_gate_locked` key’i.

Test notu: `test/unit/lock_bloc_test.dart` initFailed/retry ve resume hata
dallarını, `test/widget/lock_gate_test.dart` nötr doğrulama, retry ve gerçek
pin modu ekranını doğrular.

### 9.3 Hayalet yıl boşluğunun karta aktarılması — 25.11.2026

Pasif hayalet yıl fontu 18 px'ten 15 px'e indirilince bant içinde oluşan
dikey pay kartın görsel kenarlarına aktarılır:

- `GhostYear.scaledFontSize(context)` bant yüksekliğiyle aynı ölçeklenmiş
  fontu üretir. `HomeDeckLayout.ghostYearCardExtension` =
  `((bandHeight - scaledFontSize) / 2 + headerShift) × ratio` değerini
  döndürür (negatifse 0). `ghostYearHeaderShift` 3 px ve `slack / 2` ile
  sınırlıdır; `ghostYearCardExtensionRatio` 0,75'tir (mevcut payın dörtte
  üçü kadar uzatma; rakamla kart kenarı arasında ince bir boşluk kalır).
  Sonuç bant yüksekliğiyle sınırlıdır.
- `GhostYear` rakamı üst bantta 3 px **yukarı**, alt bantta 3 px **aşağı**
  kaydırır (`transformHitTests: false`). Kazanılan iç boşluk aynı ölçüde kart
  uzantısına eklenir: üst bandın alt kenarı kartın üstünü, alt bandın üst
  kenarı kartın altını büyütür. Kart yüksekliği
  `stageHeight + 2 × extension` olur ve `Stack` içinde merkezde tutulur.
- Kırpma penceresi üstte bant yüksekliğini, altta ise kart uzantısını (dikey
  kaydırmada bant yüksekliğini) kapsar. Böylece büyüyen kenarlar kırpılmaz;
  yıl overlay'i `Stack` sırası gereği kartın üzerinde kalır.
- Pay her zaman bant/rakam oranına bağlıdır: normal ölçekte kenar başına
  `(3,5 + 3) × 1,5 = 9,75 px`, büyük `textScaler` ile bant `font + 4`
  olduğunda kayma `2 px`'e kırpılır ve `(2 + 2) × 1,5 = 6 px` uzama olur.
  Kart kenarı yılın altına/üstüne yaklaşır; yıl overlay'i `Stack` sırası
  gereği kartın üzerinde kalır. 44 dp hit alanı bant merkezinde ve 22 px
  görsel bant sabit kalır.

Değişmeyenler: `GhostYear.bandHeight` (22 px taban), `ghost_year_band` /
`ghost_year_hit_area` / `deck_prev_year` / `deck_next_year` key'leri, 44 dp
dokunma hedefi, yatay `edge`/`ghostWidth` matematiği, opaklıklar, nudge
pencereleri ve `reduceMotion` kapıları. Bu statik geometri olduğu için ek
animasyon veya `reduceMotion` dalı yoktur.

Test notu: saf matematik `test/unit/home_deck_layout_test.dart` ile, kart
yüksekliği ve kırpma penceresi `test/widget/ghost_premium_test.dart` /
`test/widget/home_deck_test.dart` ile doğrulanır.

### 9.4 Dikey kaydırmada karşı yılın gizlenmesi — 25.11.2026

Kart yukarı kayarken (`drag.dy < 0`) üst banttaki **geçmiş yıl**, aşağı
kayarken (`drag.dy > 0`) alt banttaki **gelecek yıl** kaybolur; hedef yıl
görünür kalır ve caption/büyüme davranışı değişmez.

- `HomeDeckLayout.hidesGhostYear(drag, past: ...)` saf yön hesabıdır.
  `ghostYearHideThreshold` (2 px) ve altındaki mikro hareketler gizleme yapmaz;
  yatay kaydırmada (`dx != 0`) zaten `_deckSwipeAxis.horizontal` kapısı iki
  yılı da gizler.
- `_swipeIndicator` yatay kaydırmada her iki yılı gizlemeye devam eder; dikey
  kaydırmada yalnızca karşı yılı `Opacity(0)` + `IgnorePointer` ile gizler.
  Bantlar `Column` / `Positioned` içinde yer kapladığı için düzen kayması olmaz.
- Sürükleme iptal edilip `_deckDrag` sıfırlandığında veya sayfa değişip
  `_restoreDeckControls()` çalıştığında iki yıl geri gelir.

Değişmeyenler: yatay kaydırmada iki yılın birlikte gizlenmesi, yan gün
göstergelerinin dikey kaydırmada gizlenmesi, bant yüksekliği (22 px), 44 dp
hit alanı, yıl key'leri, opaklıklar, nudge pencereleri ve `reduceMotion`
davranışı. Gizleme mevcut `Opacity` katmanında yapılır; yeni animasyon yoktur.

Test notu: yön matematiği `test/unit/home_deck_layout_test.dart` ile, sürükleme
sırasındaki görünürlük `test/widget/home_deck_test.dart` ve
`test/widget/ghost_premium_test.dart` ile doğrulanır.

## 10. Mimari kapılar

- `AppStrings` tüm kullanıcı metinlerinin **tek kaynağıdır**. Takvim PDF/ARIA
  metinleri ve zaman çizelgesi başlıkları da buraya taşınmıştır;
  `TimelineStrings` yalnızca `dict.days/months` ve tarih etiketi üretimi için
  ince bir yardımcıdır.
- `core/i18n/app_locale.dart` dil normalizasyonunun ve çeviri **satır indisi**nin
  tek kaynağıdır. `AppConstants.supportedLanguages` ayar listesi sırası
  (`tr,en,de,pt,ja,ko,zh`) çeviri tablolarının sırasından
  (`tr,en,de,ja,ko,zh,pt`) farklıdır; satır indisi için asla
  `AppConstants.supportedLanguages` kullanılmaz.
  Bölge kodları (`en-US`, `pt-BR`) normalize edilir, bilinmeyen dil TR'ye düşer.
- `data/migration/migration_registry.dart` sürümlü, sıralı ve tekrar güvenli
  geçiş kaydıdır. `LegacyMigrationService` davranışı değişmeden ilk adım olarak
  eklenmiştir; başarısız adımın bayrağı yazılmaz.
- `.github/workflows/quality-gates.yml` (mevcut): `dart format --set-exit-if-changed`,
  `flutter analyze`, `flutter test --coverage` + %76 ratchet kapısı, ayrı golden
  regression adımı ve `flutter build appbundle --release --dart-define=MEMORIA_AD_TEST=false`
  kapıları — release derlemesinde üretim reklam ID'leri zorunludur; CI'da upload
  key bulunmadığından `allowDebugSigning=true` yalnızca derleme doğrulaması
  içindir, yayın artifact'ı değildir. Politika ayrıntıları `docs/quality-gates.md`.
- `core / data / domain / presentation` katmanlı düzeni korunur. Feature-first
  klasör taşıması yalnızca yol değiştirttiği için değil, parite riski artsın
  diye yapılmaz; bunun yerine kararlar saf modüllere (`interaction_policy`,
  `deck_page_math`, `deck_gesture_tracker`, `pdf_export_service`) ayrılır.

## 11. Değişiklik protokolü

1. Bu sözleşmeyi güncelle.
2. Saf Dart unit testi (`fakeAsync` + enjekte edilen `now`/`localDay`).
3. Gerekirse widget/golden testi.
4. `dart format lib test`, `flutter analyze`, `flutter test`.
5. Emülatörde ilgili akışı doğrula; tanılama logları geçiciyse kaldır.


## 12. Veri geçişi ve kurtarma — 21.11.2026 kod durumu

- Yeni tamamlanma anahtarı: memoria_legacy_migration_v2. Eski geliştirme
  sürümündeki migrated_v3 tek başına başarılı aktarım kanıtı değildir.
- Reklam/mağaza servisi başlamadan HTTPS ardından HTTP localhost okunur.
  MemoriaJournalDB v2, web CryptoKey ve Android memoria_journal_v2 alias'ı
  korunur. Eski IndexedDB/localStorage/Keystore kaynakları silinmez.
- Aynı kimlikte farklı notlar deterministik kimlikle korunur. İki origin'de
  farklı PIN, okunamayan gün/fotoğraf veya arşivlenmiş bozuk kayıt varsa geçiş
  tamamlanmaz. Otomatik atlama ve başarı bayrağı yazma yoktur.
- SQLite günleri ve şifreli yeniden oynatma günlüğü tek transaction'dadır.
  Satır hash'leri doğrulanır; tercihler/PIN/ödül/haklar tekrar güvenli yazılır;
  tamamlandı bayrağı en son yazılır. Eski geçiş günlüğü şifreli korunur.
- PIN formatı doğrulanır; eski dört haneli düz PIN PBKDF2'ye yükseltilir.
  Mevcut Flutter PIN'i/tercihi silinmez; ödüllerde en uzun süre, haklarda birleşim.
- Üretim yedek içe aktarımı gün+extras tek SQLite transaction'ıdır. Okunamayan
  günlere yazma/silme/import, okunamayan extras'ın üstüne import ve eksik
  defteri tam yedek olarak dışa aktarma engellenir.
- Kurtarma kopyası memoria-device-recovery biçimindedir; günlük anahtarı
  dosyaya konmaz. Aynı cihazdaki anahtara bağlıdır, normal taşınabilir yedek
  değildir. Bunun için otomatik içe aktarma/kayıp anahtar kurtarma vaadi yoktur.
- Android güvenli depolama resetOnError:false kullanır; anahtar hatasında
  otomatik silme yapılmaz. Kayıt başarısızsa editör metni/fotoğrafı tutulur.
- Bildirim planı ayrı Keystore anahtarıyla şifrelidir. 18:00 günlük ve 30
  günlük 11:00 anı planı vardır. Alarm inexact olduğundan Android teslim
  saatini erteleyebilir. Kilit modunda içerik gizlenir; reboot/saat değişimi
  receiver planı yeniden kurar. İlk başarılı not sonrası izin istenir.
- Kaynak araç zinciri: Flutter 3.38.9 / Dart 3.10.8 / JDK17,
  AGP8.13.2 / Gradle8.13 / Kotlin2.3.20 / API36 / min24.
  in_app_purchase3.3.0 + android0.5.0 Billing8.0.0 kullanır.
  SDK ayrı klasöre kuruldu ve pubspec.lock yeni SDK ile çözüldü.
- Mağaza sorgusu, startup restore, kullanıcı `Satın al` ve `Satın alımları
  geri yükle` çağrıları 10 saniyeyle sınırlıdır. Timeout `IAP_STORE_UNAVAILABLE`
  olarak bildirilir; premium bölümü mağaza kullanılamıyor uyarısını gösterir.
  Butonlar yeniden denemek için açık kalır, haklar/önbellek değişmez.
- SQLite v2 fotoğrafları bağımsız şifreli satırlarda saklar. Arayüz gerektiğinde
  fotoğrafı okur ve küçük önizlemeler kullanır. Eski SQLite satırları, resim
  ve referans aynı işlemde yazılarak gün gün dönüştürülür. Yedekler fotoğrafı
  yine data URL olarak içerir. Cihaza bağlı kurtarma kopyası şifreli ekleri içerir.
- WebView, her günün şifreli geçici SQLite kaydı tamamlanınca sıradaki günü
  gönderir. Bütün kaynaklar ve PIN/tercihler doğrulandığında geçici günler
  tek işlemde görünür olur. Önceki IndexedDB v1 ve localStorage biçimleri bir
  değerde tüm defteri sakladığından bu eski kaynakların ilk okuması hâlâ
  bellekte açılır. Taşınabilir yedeklerde mevcut 100 MiB sınırı geçerlidir.
- Yeni kod için uygulama testi, analiz, derleme ve Run ertelendi.
