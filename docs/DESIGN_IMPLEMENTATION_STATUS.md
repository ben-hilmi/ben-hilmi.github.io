# Tasarım Şartnamesi — Uygulama Durumu

Bu belge `docs/DESIGN_AUDIT.md` (174 bulgu) ve `docs/DESIGN_SPEC.md` (çözüm şartnamesi) üzerinde **fiilen yapılan** değişiklikleri ve kalan işleri gösterir.

## Tamamlanan (P0 — güven ve çekirdek etkileşim)

| Bulgu | Yapılan | Dosya |
|---|---|---|
| U3 | Dil değişince `JournalLanguageChanged`, `LockLanguageChanged`, `ThemeLanguageChanged` olayları da gönderiliyor; BLoC mesajları eski dilde kalmıyor | `lib/app.dart` |
| A2 | Android predictive back açıldı (`enableOnBackInvokedCallback`) | `android/app/src/main/AndroidManifest.xml` |
| A1 | Kilit ekranı, migrasyon ekranı ve tam kart reklam `PopScope` ile korunuyor; reklamda Back kapatıyor | `lock_screen.dart`, `legacy_migration_screen.dart`, `full_card_native_ad.dart` |
| U1 / A8 | **İlk yatay kaydırma reklam tarafından engellenmiyor**; kadans ikinci kaydırmadan itibaren devrede | `lib/presentation/screens/home/home_deck_motion.dart`, `home_deck.dart` |
| B2 | Ayar Switch'i çift tetiklenmiyor (satır `onTap` kaldırıldı) | `settings_components.dart` |
| B1 | Takvim gün hücresi gerçekten 44dp, aralık 8dp | `calendar_grid.dart` |
| B4 | Onboarding ilham çipleri `GridView` yerine `Wrap` — üst üste binme yok | `onboarding_modal.dart` |
| U2 | Soğuk açılışta boş defter yerine iskelet + localized "yükleniyor" | `home_deck_view.dart` |
| U15 | PIN 4–8 hane girilince otomatik doğrulanıyor, ayrı Unlock adımı kalktı | `lock_screen.dart` |
| U8 / U9 / A17 | Yeni kullanıcı migrasyon ekranını görmüyor; "uygulamaya geç" kalıcı `prefMigrationSkipped` yazıyor | `main.dart`, `app_constants.dart` |
| B25 / R1 / R2 | Masaüstü ikonları ve başlıklar `t.foreground` / `t.navigationIcon`; blossom ve glass metin kontrastı düzeltildi | `home_deck_view.dart`, `deck_widgets.dart`, `settings_appearance_view.dart`, `memoria_toast.dart` |
| R3 / R4 | Switch pasif track görünür hale getirildi | `settings_components.dart` |
| A3 | Biyometrik gerekçe artık cümle: 7 dilde `biometricReason` | `app_strings*.dart`, `lock_bloc.dart` |
| A22 / P24 | Biyometrik tuşun semantic label'i `'☺'` yerine localized tooltip | `lock_screen.dart` |
| P1 / U25 / P2 | Ürün adı tek "Memoria"; kişisel imza kaldırıldı; iOS launch görseli artık gerçek marka ve koyu zemin | `app_constants.dart`, `settings_screen.dart`, `home_deck_view.dart`, `global_error_handler.dart`, `ios/**` |
| T6 / T21 | 8–9px yazılar 11px'e yükseltildi; ghost yılın geçici tarih caption'ı tamamen kaldırıldı | `memoria_geometry.dart`, `ghost_year.dart` |
| T4 / T5 / P13 / U11 | Emoji ikonları 7 dil kataloğundan temizlendi; i18n emoji kapası eklendi; boş kart ikonu Material `Icons.auto_stories_rounded` | `v120_copy.dart`, `app_strings/*.dart`, `i18n_parity_test.dart`, `day_card_components.dart` |
| U10 | PIN kurtarma: "PIN'i unuttum" penceresi geçerli Navigator context'inde açılıyor; "Yedekten geri yükle" gerçek akışı tetikliyor; başarıda `LockPinCleared`, iptalde kilit korunuyor | `lock_screen.dart`, `lock_gate.dart`, `app.dart`, `lock_screen_test.dart` |
| P21 / B20 | Premium ürün kartı mağaza fiyatını `IapRepository.productPrices` üzerinden gösteriyor; fiyat yoksa gizleniyor; 2 fayda metni 7 dilde | `iap_repository.dart`, `iap_repository_impl.dart`, `settings_purchase.dart`, `premium_purchase_test.dart` |
| U21 / U22 / A21 | Toast tek kanalı: `MemoriaToastScope` + host uygulama kökünde; ana ekran, ayarlar ve migrasyon aynı kuyruğa yazıyor; doğrudan `ScaffoldMessenger` kalmadı | `app.dart`, `main.dart`, `memoria_toast.dart`, `home_deck.dart`, `settings_components.dart`, `legacy_migration_screen.dart` |
| T2 / T6 / T7 / T16 / T17 | `AppType` 7 kademeli ölçek `ThemeData.textTheme` ve button stillerine bağlandı; 8/9px ve kesirli `fontSize` literal'leri temizlendi; kaynak tarama testi eklendi | `app_type.dart`, `theme_tokens.dart`, `app_type_test.dart` |
| Kontrast kapısı | 6 tema × 8 metin/yüzey çifti AA eşiği ayrı CI adımında; mevcut testler kullanıldı, yeni araç eklenmedi | `.github/workflows/quality-gates.yml`, `theme_contrast_test.dart`, `theme_tokens_test.dart`, `docs/quality-gates.md` |
| U21 / U22 | Haptic sözlüğü tipli: `FeedbackKind` (tap/commit/destructive/nav) tek API; tüm doğrudan `light()/selection()` çağrıları bağlandı | `memoria_feedback.dart`, `memoria_feedback_test.dart`, 15 presentation dosyası |
| P20 | Zaman çizelgesindeki ölü `adBuilder` hook'u kaldırıldı; grup aralarında reklam satırı oluşmuyor | `timeline_modal.dart`, `home_deck.dart`, `timeline_modal_test.dart` |
| P1 / U25 | PDF metadata yazarı `AppConstants.appName` üzerinden tek marka adı | `pdf_export_service.dart` |
| U21 | Ses/titreşim ayar etiketleri 7 dilde kısa ve tutarlı (`Sound`/`Ses`/`Ton` …) | `app_strings/*.dart` |
| U10 | PIN kurtarma: `fromDependencies` geri çağrıyı taşıyor; dosya seçici hatası toast ile görünüyor; geri yükleme özeti toast ile gösteriliyor; unut-PIN dialog'u bariyer dokunuşuna kapanmıyor | `app.dart`, `lock_screen.dart`, `lock_screen_test.dart` |
| U7 / B15 / B16 / U27 | Yedekleme sonrası dosya adı, üst dizin ve boyut kalıcı kayda yazılıyor; ayarlarda `backup_last_file` kartı olarak gösteriliyor | `crypto_constants.dart`, `backup_strings.dart`, `backup_modal.dart`, `backup_flow_test.dart` |
| U14 | Ayarlar gerçek `MaterialPageRoute` (`SettingsPage`) olarak açılıyor; önizleme belirteçleri sayfa zeminine/kart yüzeyine de uygulanıyor | `home_deck_dialogs.dart`, `settings_page.dart`, `home_deck_test.dart` |
| A5 | Bildirim izni rationale/kalıcı ret algılanıyor; tek toast kanalında "İzin ver" / "Ayarlarda aç" connector'ı gösteriliyor; 7 dilde metinler | `journal_reminders.dart`, `home_deck.dart`, `v120_copy.dart`, `platform_permission_bridge_test.dart` |
| A9 / A10 / A11 | Android `installSplashScreen()`, `postSplashScreenTheme`, koyu startup/NormalTheme ve API 31+ marka vektörü; günlük/geçmiş anılar için ayrı bildirim kanalları ve açıklamaları | `MainActivity.kt`, `MemoriaServices.kt`, `res/values*/styles.xml`, `ic_splash_memoria.xml` |
| A12 | Uygulama içi dil Android per-app locale'e iletiliyor; launcher adı ve kanal metinleri 7 dilde; native köprü hataları Flutter akışını bozmuyor | `platform_locale.dart`, `main.dart`, `app.dart`, `res/xml/locales_config.xml`, `res/values-*/strings.xml` |
| Platform kapısı | Android splash/locale/izin belirteçleri de `check_platform_support.dart` ile statik olarak korunuyor | `tools/check_platform_support.dart` |
| A14 / A15 / A19 | İki origin için dürüst ilerleme ve geçen süre; iptal/geri tuşu onay dialog'u, WebView completer iptali kaynak veriyi koruyor; başlangıç dili platform locale'inden alınıyor, kayıtlı tercih override ediyor | `legacy_migration_screen.dart`, `main.dart`, `app_strings/*.dart`, `legacy_migration_screen_test.dart` |
| A16 | PIN çakışması artık sessiz çözülmüyor: converter adayları kullanıcıya soruyor, seçim recovery journal ve güvenli depoya yazılıyor; kalıcı "hangi PIN korundu" notu gösteriliyor | `legacy_web_export.dart`, `legacy_migration_service.dart`, `legacy_migration_screen.dart`, `legacy_migration_test.dart`, `large_journal_test.dart` |
| A6 | Günlük (varsayılan 18:00) ve geçmiş anı (varsayılan 11:00) saatleri ayarlarda `TimePicker` ile seçiliyor; `HH:mm` tercihi plana, native alarma ve doğrulayıcıya taşınıyor; saat değişince plan yeniden kuruluyor | `journal_reminders.dart`, `main.dart`, `settings_screen.dart`, `MemoriaServices.kt`, `check_platform_support.dart`, `settings_reminder_times_test.dart` |
| A7 | Foreground'daki opak kare alfa'ya çevrildi; adaptive ikonlarda tek background kaldı; legacy `ic_launcher_round.png` gerçek daire olarak üretiliyor (her yoğunlukta kare dosyadan farklı SHA-256); üretim idempotent ve statik kapı + piksel testiyle korunuyor | `tools/generate_launcher_icons.dart`, `mipmap-*/ic_launcher*.png`, `check_platform_support.dart`, `launcher_icons_test.dart` |
| T4 / T5 / P5 / P13 | Arayüzdeki `✦` glyph'leri ve dil bayrağı emojileri Material ikonlarına çevrildi; kullanılmayan `feather_icon.dart` silindi; emoji/elle çizilen ikon regresyonu kapı testiyle engelleniyor | `deck_widgets.dart`, `calendar_grid.dart`, `settings_appearance_view.dart`, `ui_icon_gate_test.dart` |
| L1 / L2 / L10 / P1 / P7 | `MemoriaSpacing` (4/8/16/24/32), `MemoriaRadius` (12/20/24/28), `MemoriaElevation` (subtle/raised/focused/overlay), `MemoriaMotion` (120/220/400 + tek ease-out) tek kaynak; eski `MemoriaGeometry` sabitleri alias; kart/dialog gölgeleri ve geçişler token'a bağlandı | `design_tokens.dart`, `memoria_geometry.dart`, `motion.dart`, `day_card.dart`, `app_dialog.dart`, `design_tokens_test.dart` |
| T4 / P5 | Son iki ikon ailesi de birleşti: `NavigationSymbols` çağrıları `Icons.*_rounded`'a çevrildi, 5 glyph'lik özel font + lisans + pubspec kaydı + golden font yükleyicisi silindi; `ui_icon_gate_test` ve `font_lock_test` geri dönüşü engelliyor | `day_card_header_navigation.dart`, `composer_bar.dart`, `home_deck_view.dart`, `pubspec.yaml`, `golden_helpers.dart` |

## Tamamlanan (kalan denetim maddeleri — A13–A26)

| Bulgu | Yapılan | Dosya |
|---|---|---|
| A13 | Çöküş ekranı üretimde ham `report.message` / stack göstermiyor; genel güvenli metin gösteriliyor. Detay paneli ve "kopyala" yalnızca `kDebugMode` içinde; debug widget ağacı birebir korundu | `crash_screen.dart`, `fallback_crash_screen_test.dart`, golden suite |
| A18 | Migrasyon hata ekranına uygulama içi "kurtarma yardımı" eklendi; dialog gövdesi mevcut yedekleme/geri yükleme metinlerinden türetildi, uydurma mailto/URL yok. 7 dilde yeni key | `legacy_migration_screen.dart`, `app_strings/*.dart`, `legacy_migration_screen_test.dart` |
| A20 | `showMemoriaDialog` tek API oldu: mobilde Android `ModalBottomSheet`, iOS `CupertinoSheetRoute`, geniş pencere/web'de mevcut üst hizalı `showGeneralDialog`. Uzun içerik kaydırmada taşmıyor | `app_dialog.dart`, `main.dart`, `home_deck_test.dart`, `pubspec.yaml` |
| A23 | UMP formu ilk kez açılmadan önce tek seferlik uygulama içi açıklama gösteriliyor; karar yine UMP'ye ait. `tagForUnderAgeOfConsent` varsayılan `false`, yalnızca `--dart-define=MEMORIA_UNDER_AGE=true` ile değişiyor | `main.dart`, `ad_constants.dart`, `ad_repository_impl.dart`, `app_constants.dart`, `app_strings/*.dart` |
| A24 | Onboarding kopyasındaki "100% Çevrimdışı & Şifreli" ve "Kolay Yedek" iddiaları cihazda şifreli saklama + reklam/satın alma için internet ve "Manuel Dışa Aktarma" ile değiştirildi (7 dil) | `app_strings/*.dart`, `i18n_parity_test.dart` |
| A25 | Native reklam fallback renkleri Flutter temasından gelen `customOptions` yoksa cihaz tema attr'larından, metinler 7 dilde Android kaynaklarından alınıyor; rozet/etiket boyutu 11sp ve yapılandırılabilir, metin rengi zemine göre seçiliyor | `MemoriaNativeAdFactory.kt`, `ad_native.dart`, `home_ad_style.dart`, `res/values-*/strings.xml`, `ad_native_style_test.dart` |
| A26 | `ThemeTokens.systemUiOverlayStyle` tek kaynak; `withSystemChrome()` tüm kabuklarda `AnnotatedRegion` uyguluyor, `main()` başlangıç overlay'ini de aynı token'dan ayarlıyor | `theme_tokens.dart`, `system_chrome.dart`, `main.dart`, `app.dart`, migrasyon/çöküş kabukları |

## Doğrulama
- `flutter analyze --no-pub` → temiz
- `dart format --set-exit-if-changed lib test tools` → temiz
- `flutter test --no-pub` → **533/533**
- `flutter test --no-pub --coverage` → **533/533**, kapsam **%81,46 (10911/13395)**
- `dart run tools/check_coverage.dart coverage/lcov.info` → geçti (eşik %79)
- `dart run tools/check_platform_support.dart` → geçti
- 7 dil kataloğu senkron: `AppStrings.keys` **231**, `BackupStrings` 48, `LockStrings` 15, `V120Copy` 15
- `flutter test --no-pub test/unit/theme_contrast_test.dart test/unit/theme_tokens_test.dart` → 9/9 (6 tema × 8 çift AA)
- `flutter build apk --debug --no-pub` → geçti (JDK 17 + SDK 36.1, native Kotlin doğrulandı; A25 için geçersiz `android.R.attr.colorSurface` yerine `colorBackground` kullanıldı)
- Golden testler → 8/8 geçti; bu oturumda **PNG değişmedi** (A13 debug kapısı test/golden davranışını korudu). Önceki fazda 10 mevcut görsel ikon ailesi birleşmesi nedeniyle yenilendi ve 24 yeni tam ekran akış görseli (6 tema × 4 ekran) eklendi; renk token'ları değişmedi

## Kalan (P1–P4 — ayrı geçişler gerektirir)

Aşağıdaki maddeler **tamamlanmadı**; iddia edilmemeli:

### P1 — tasarım vakfı
- Boşluk/radius/elevation/motion aileleri `design_tokens.dart` içinde tek kaynak; `MemoriaGeometry` bu değerlerin alias'ı. Tüm UI geçişleri 120/220/400ms ve tek ease-out curve'e bağlandı; debounce, debounce/pulse/deneme süreleri iş mantığı olarak aile dışında kaldı. Kalan iş: çizim/illüstrasyon dosyalarındaki özel radius ve L3 blur temizliği (B24, B41, B44).
- Tek ikon ailesi tamamlandı: `Icons.*_rounded` dışında ikon fontu kalmadı; `NavigationSymbols` ve özel Material Symbols fontu silindi, golden harness font yüklemesi kaldırıldı.

### P2 — akışlar
- Migrasyon A14 (dürüst ilerleme/iptal), A15 (çıkış onayı), A16 (PIN çakışması kullanıcı seçimi), A17 (startup tetikleme), A18 (uygulama içi kurtarma yardımı) ve A19 (doğru dil) tamam
- Yedekleme: iki yedekleme eylemi hâlâ aynı etiketi kullanıyor (B15); dosya kaydı ve kalıcı sonuç kartı tamam
- A20 sheet akışları kod ve widget testi düzeyinde tamam; Android/iOS cihazda gerçek sheet geçişi, güvenli alan ve klavye davranışı doğrulanmadı
- A23 açıklama akışı kod olarak tamam; UMP formuyla birlikte cihazda ilk açılış/tekrar açılış doğrulanmadı
- A25 native reklam fallback'i Kotlin derlemesiyle doğrulandı; gerçek reklam görseli ve koyu/açık tema kontrastı cihazda doğrulanmadı

### P3 — platform
- Android splash/locale/izin/kanal yapılandırması **kod olarak tamam**; `flutter doctor -v` JDK 17 + SDK 36.1 doğruladı, `flutter build apk --debug --no-pub` yerel olarak geçti. Bu derleme gerçek bir Kotlin hatasını (`LocaleListCompat.forLanguageTag`) ortaya çıkardı ve düzeltildi; statik kapıya eklendi. Gerçek cihaz/API 31+ görsel ve izin akışı hâlâ doğrulanmadı (cihaz/emülatör yok)
- Hatırlatıcı saati kullanıcı seçimi kod olarak tamam (A6); gerçek Android alarm zamanı cihazda doğrulanmadı, `optInt("hour"/"minute")` belirteçleri statik kapıyla korunuyor
- Launcher varlıkları kod olarak düzeltildi (A7); gerçek cihaz/launcher maskesi görsel doğrulaması yapılmadı, şeffaflık ve daire/kare ayrımı statik kapı + piksel testiyle korunuyor
- iOS signing / bundle / App Store Connect ve iOS launch görseli doğrulaması (macOS gerekli)

### P4 — premium katman
- Tam ekran golden kapsamı tamamlandı: `flow_golden_test.dart` 6 tema × 4 kritik ekranı (günlük akışı, kilit, ayarlar sayfası, çöküş) kapsıyor; 24 yeni PNG, deterministik yıl/harness. Mevcut 10 golden ikon ailesi birleşmesi nedeniyle kasıtlı olarak yenilendi; PR'de `golden-update` etiketi gerekli

## Neden hepsi tek seferde yapılmadı?

174 bulgunun önemli bir kısmı **çapraz kesen refactor** gerektiriyor: tipografi/ikon/marka değişimi golden'ları ve 7 dil kataloğunu etkiliyor; PIN kurtarma ve migrasyon akışı yeni veri anahtarları ve dozlarca test istiyor; Android/iOS launching görsel varlıkları macOS/Studio gerektiriyor. Bunlar uygulama bütünlüğünü korumak için ayrı fazlar hâlinde ilerletilmeli. Bu oturumda **P0 tamamlandı**; P1'den tipografi ölçeği, kontrast kapısı, haptic sözlüğü, toast tek kanalı, arayüz emoji/✦/bayrak temizliği, token aileleri (`design_tokens.dart`) ve tek Material ikon ailesi (`Icons.*_rounded`) tamamlandı; PIN kurtarma, yedekleme sonuç kaydı, ayarlar route'u, Android splash/locale/izin/kanal paketi, hatırlatıcı saati (A6), launcher varlıkları (A7) ve tam ekran golden kapsamı (P4) de tamamlandı. Kalan denetim maddeleri A13, A18, A20, A23, A24, A25 ve A26 da kod/test düzeyinde tamamlandı. Kalan: iOS launch/signing doğrulaması (macOS gerekli), gerçek cihazda splash/izin/alarm/sheet/UMP/native reklam akışları ve illüstrasyon radius/L3 blur temizliği (B24, B41, B44).
