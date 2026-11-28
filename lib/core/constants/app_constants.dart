/// Uygulama genelinde kullanılan sabitler — PRD v3.0.
///
/// Dikkat: `v120` eski React + Capacitor sürümünün adıdır; bu dosyanın
/// bulunduğu Flutter projesinin sürümü değildir.
abstract final class AppConstants {
  static const String appName = 'Memoria';

  /// `pubspec.yaml` → `version:` alanının `+` (build number) öncesi kısmı.
  ///
  /// Tek kaynak burasıdır; `test/unit/app_version_test.dart` bu değerin
  /// pubspec ile aynı olduğunu doğrular. Sürüm yükseltirken ikisini birlikte
  /// güncelleyin — test aksi halde kırılır.
  static const String appVersion = '12.1.0';

  /// Play Store güncellemesinin çalışması için zorunlu kimlik (APK'dan doğrulandı).
  ///
  /// `android/app/build.gradle` içindeki `applicationId` ile aynı olmak
  /// zorundadır; `test/unit/app_version_test.dart` bunu doğrular.
  static const String applicationId = 'com.memoriacards.app';

  static const String defaultThemeId = 'midnight';

  /// Yayınlanan v120 kaynak kodundaki 7 dil (Vite `locales/index.js:11`).
  static const List<String> supportedLanguages = <String>[
    'tr',
    'en',
    'de',
    'pt',
    'ja',
    'ko',
    'zh',
  ];

  /// Yayınlanan AAB (`index-C9dYWbyD.js`) içindeki `Kr` sözlüğünün anahtar sırası.
  static const List<String> themeIds = <String>[
    'sage',
    'light',
    'dim',
    'midnight',
    'glass',
    'blossom',
  ];

  /// Ödüllü/satın alınabilir temaların görsel kimlikleri.
  static const List<String> premiumThemeIds = <String>['sage', 'blossom'];

  /// Vite `fullCardNativeAdConfig.js:11-23` — kalıcı full-card kadansı.
  static const String prefFullCardCadence = 'memoria_full_card_cadence_v1';
  static const int fullCardCadenceVersion = 2;
  static const int maxVisitedCadenceDates = 10000;
  static const Duration nativeInstallGrace = Duration(hours: 24);
  static const Duration nativeCacheExpiry = Duration(minutes: 50);
  static const Duration nativeWarmup = Duration(seconds: 15);

  /// Vite `fullCardNativeAdConfig.js:41-45` — tanılama anahtarları.
  static const String prefFullCardAdDiagnostics =
      'memoria_full_card_ad_diagnostics';
  static const String prefAdLastEvent = 'memoria_ad_last_event';
  static const String prefAdConfigError = 'memoria_ad_config_error';

  /// A23 — UMP formundan önce uygulama içi açıklamanın gösterildiğini kaydeder.
  static const String prefAdConsentIntroShown =
      'memoria_ad_consent_intro_shown_v1';

  /// Vite `NativeSponsoredSlot.jsx` — tam kart yuvası ölçüleri.
  static const double nativeFullCardMinHeight = 366;
  static const double nativeFullCardMinWidth = 224;
  static const int nativeMaxTrackedIds = 128;

  static const Duration rewardedThemeDuration = Duration(days: 7);

  // Tercih anahtarları.
  static const String prefMigratedV3 = 'memoria_migrated_v3';
  // Older development builds set the v3 flag even on Skip. Do not trust it
  // as proof that both Capacitor origins and protected preferences migrated.
  static const String prefLegacyMigrationComplete =
      'memoria_legacy_migration_v2';

  /// Kullanıcı "uygulamaya geç" dediyse migrasyon ekranı bir daha açılmaz.
  static const String prefMigrationSkipped = 'memoria_migration_skipped_v1';
  static const String prefNoteAppearance = 'diary_note_appearance';

  /// Eski sürümden kalan tek anahtarlı ödül süresi (geri uyumluluk için okunur).
  static const String prefThemeRewardUntil = 'memoria_theme_reward_until';

  /// Satın alınan non-consumable SKU'ların JSON listesi (cold-start geri yükleme).
  /// Güvenli Mod bu anahtarı asla silmez (bkz. [safeModeKeys] yorumu).
  static const String prefPurchasedSkus = 'memoria_purchased_skus_v1';

  /// AAB'de ödül süreleri tema başına tutulur.
  static const String prefSageRewardUntil = 'memoria_sage_reward_until_v1';
  static const String prefBlossomRewardUntil =
      'memoria_blossom_reward_until_v1';

  /// Güvenli Mod'un asla dokunmaması gereken tüm ödül anahtarları.
  static const List<String> prefRewardUntilKeys = <String>[
    prefSageRewardUntil,
    prefBlossomRewardUntil,
    prefThemeRewardUntil,
  ];

  /// Tema kimliği → güvenli depolama anahtarı.
  static String rewardKeyForTheme(String id) => switch (id) {
    'sage' => prefSageRewardUntil,
    'blossom' => prefBlossomRewardUntil,
    _ => prefThemeRewardUntil,
  };

  /// Depolama anahtarı → tema kimliği. Eski tek anahtar `null` döner ve
  /// tüm premium temalara uygulanır (migrasyon davranışı).
  static String? themeIdForRewardKey(String key) => switch (key) {
    prefSageRewardUntil => 'sage',
    prefBlossomRewardUntil => 'blossom',
    _ => null,
  };

  static const String prefTheme = 'diary_theme';
  static const String prefLanguage = 'diary_lang';
  static const String prefLockTimeout = 'memoria_lock_timeout';

  /// Vite `AppLockSettings.jsx` — değerler: off / device / pin.
  /// Güvenli Mod tarafından silinmez (bkz. `safeModeKeys`).
  static const String prefLockMode = 'memoria_lock_mode';
  static const String prefSoundEnabled = 'memoria_sound_enabled';
  static const String prefHapticsEnabled = 'memoria_haptics_enabled';

  /// A6 — kullanıcının günlük/geçmiş anı bildirim saatleri (`HH:mm`).
  static const String prefDailyReminderTime = 'memoria_daily_reminder_time';
  static const String prefPastReminderTime = 'memoria_past_reminder_time';
  static const String defaultDailyReminderTime = '18:00';
  static const String defaultPastReminderTime = '11:00';

  /// Vite `useOnboardingFlow.js` — ilk-kurulum rehberi ve gün ipucu anahtarları.
  static const String prefOnboardedV8 = 'memoria_onboarded_v8';
  static const String prefOnboardedLegacy = 'diary_onboarding_done';
  static const String prefDayHintUntil = 'memoria_day_hint_until';

  /// Masaüstü odak modu: yan panelleri gizler, yalnızca gün kartını bırakır.
  static const String prefFocusMode = 'memoria_focus_mode';

  /// Vite `useOnboardingFlow.js:6` — `72 * 60 * 60 * 1000`.
  static const Duration dayHintDuration = Duration(hours: 72);

  /// PRD v3 §14 — Güvenli Mod yalnızca bu görsel tercihleri sıfırlar.
  /// Diğer hiçbir anahtar (veri, PIN, satın alma, ödül, migrasyon) silinmez.
  static const List<String> safeModeKeys = <String>[
    prefTheme,
    'memoria_glass_blur_sigma',
    'memoria_sound_enabled',
    'memoria_haptics_enabled',
    'memoria_animations_enabled',
    'memoria_note_text_size',
    // Vite `safeMode.js:3-12` — bozuk kadans/onboarding/ipucu durumundan
    // çıkışı güvence altına alan ek anahtarlar.
    prefFullCardCadence,
    prefFullCardAdDiagnostics,
    prefAdLastEvent,
    prefAdConfigError,
    prefOnboardedV8,
    prefDayHintUntil,
    prefFocusMode,
    'memoria_review_prompt_state',
  ];
}
