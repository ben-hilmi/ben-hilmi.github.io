import 'app_locale.dart';

part 'app_strings/tr.dart';
part 'app_strings/en.dart';
part 'app_strings/de.dart';
part 'app_strings/ja.dart';
part 'app_strings/ko.dart';
part 'app_strings/zh.dart';
part 'app_strings/pt.dart';

/// PRD v3 §11 — tüm kullanıcı metinleri 7 dilde.
///
/// `dateKey` her dilde `YYYY-MM-DD` kalır; yalnızca gösterim ve metinler
/// değişir. Bilinmeyen dil kodu güvenli biçimde Türkçe'ye düşer.
class AppStrings {
  const AppStrings(this.language);

  final String language;

  static const AppStrings tr = AppStrings('tr');

  /// Bölge kodları ve bilinmeyen diller için tek normalizasyon kaynağı.
  String get _code => AppLocale.canonical(language);

  static const Map<String, Map<String, String>> _translations = {
    'tr': _stringsTr,
    'en': _stringsEn,
    'de': _stringsDe,
    'ja': _stringsJa,
    'ko': _stringsKo,
    'zh': _stringsZh,
    'pt': _stringsPt,
  };

  String _v(String key) {
    final String? translated = _translations[_code]?[key];
    if (translated != null) return translated;
    throw StateError('Eksik çeviri anahtarı: $key');
  }

  /// Testler ve bakım için tüm anahtarlar.
  static List<String> get keys => _stringsTr.keys.toList();

  /// Anahtara göre ham çeviri (doğrulama ve bakım için).
  String value(String key) => _v(key);

  /// Dil kodu → yerel dil adı (7 dil sabit, çevrilmez).
  static String languageName(String code) => switch (code) {
    'tr' => 'Türkçe',
    'en' => 'English',
    'de' => 'Deutsch',
    'ja' => '日本語',
    'ko' => '한국어',
    'zh' => '中文',
    'pt' => 'Português',
    _ => code,
  };

  String get settings => _v('settings');
  String get settingsAppearance => _v('settingsAppearance');
  String get settingsSensory => _v('settingsSensory');
  String get settingsSecurity => _v('settingsSecurity');
  String get settingsAbout => _v('settingsAbout');
  String get settingsMoreOptions => _v('settingsMoreOptions');
  String get soundLabel => _v('soundLabel');
  String get hapticsLabel => _v('hapticsLabel');
  String get guideBtn => _v('guideBtn');
  String get guideSubtitle => _v('guideSubtitle');
  String get privacyOptions => _v('privacyOptions');
  String get consentIntroTitle => _v('consentIntroTitle');
  String get consentIntroBody => _v('consentIntroBody');
  String get consentIntroAccept => _v('consentIntroAccept');
  String get previewEnded => _v('previewEnded');
  String get offlineStorageNotice => _v('offlineStorageNotice');
  String get pinActiveStatus => _v('pinActiveStatus');
  String get pinInactiveStatus => _v('pinInactiveStatus');
  String get forgotPin => _v('forgotPin');
  String get forgotPinDialogTitle => _v('forgotPinDialogTitle');
  String get forgotPinDialogDesc => _v('forgotPinDialogDesc');
  String get restoreFromBackup => _v('restoreFromBackup');
  String get copy => _v('copy');
  String get copySuccess => _v('copySuccess');
  String get edit => _v('edit');
  String get cardColor => _v('cardColor');
  String get colorYellow => _v('colorYellow');
  String get colorRed => _v('colorRed');
  String get colorBlue => _v('colorBlue');
  String get colorGreen => _v('colorGreen');
  String get colorPurple => _v('colorPurple');

  /// `EntryAccent.id` için yerelleştirilmiş renk adı.
  String colorLabel(String id) => switch (id) {
    'yellow' => colorYellow,
    'red' => colorRed,
    'blue' => colorBlue,
    'green' => colorGreen,
    'purple' => colorPurple,
    _ => cardColor,
  };

  String get deleteConfirm => _v('deleteConfirm');
  String get undo => _v('undo');
  String get moreMemories => _v('moreMemories');
  String get saveError => _v('saveError');
  String get loadError => _v('loadError');
  String get retry => _v('retry');
  String get unreadable => _v('unreadable');
  String get recoveryExport => _v('recoveryExport');
  String get recoveryHelp => _v('recoveryHelp');
  String get keyUnavailable => _v('keyUnavailable');
  String get theme => _v('theme');
  String get premium => _v('premium');
  String get languageLabel => _v('language');
  String get security => _v('security');
  String get buy => _v('buy');
  String get restorePurchases => _v('restorePurchases');
  String get purchased => _v('purchased');
  String get storeUnavailable => _v('storeUnavailable');
  String get purchaseFailed => _v('purchaseFailed');
  String get premiumBenefitPermanent => _v('premiumBenefitPermanent');
  String get premiumBenefitThemes => _v('premiumBenefitThemes');
  String get sageTheme => _v('sageTheme');
  String get blossomTheme => _v('blossomTheme');
  String get rewardBody => _v('rewardBody');
  String get themeLockedMessage => _v('themeLockedMessage');
  String get rewardGranted => _v('rewardGranted');
  String get cancel => _v('cancel');
  String get watchReward => _v('watchReward');
  String get rewardFailed => _v('rewardFailed');
  String get composerHint => _v('composerHint');
  String get composerOtherDateHint => _v('composerOtherDateHint');
  String get inspiration => _v('inspiration');
  String get randomMemory => _v('randomMemory');
  String get attachFile => _v('attachFile');
  String get photoAttached => _v('photoAttached');
  String get send => _v('send');
  String get saveNote => _v('saveNote');
  String get finishDraft => _v('finishDraft');
  String get draftSaveError => _v('draftSaveError');
  String get deleteEntry => _v('deleteEntry');
  String get timeline => _v('timeline');

  /// v120 uyumluluk anahtarları. Yeni rastgele anı akışı `randomMemory` /
  /// `emptyText` kullanır; bu liste yalnızca eski yedek/restore yolları için korunur.
  @Deprecated('Legacy v120 dice prompts; use randomMemory/emptyText.')
  List<String> get dicePrompts => <String>[
    _v('dicePrompt1'),
    _v('dicePrompt2'),
    _v('dicePrompt3'),
    _v('dicePrompt4'),
    _v('dicePrompt5'),
  ];

  String get emptyPrompt => _v('emptyPrompt');
  String get emptyText => _v('emptyText');
  String get noEntries => _v('noEntries');
  String get saved => _v('saved');
  String get deleted => _v('deleted');
  String get lockedTitle => _v('lockedTitle');
  String get unlock => _v('unlock');
  String get biometric => _v('biometric');
  String get biometricReason => _v('biometricReason');
  String get deleteKey => _v('deleteKey');
  String get crashTitle => _v('crashTitle');
  String get copyDetails => _v('copyDetails');
  String get startSafeMode => _v('startSafeMode');
  String get copied => _v('copied');
  String get safeModeTitle => _v('safeModeTitle');
  String get safeModeBody => _v('safeModeBody');
  String get backToApp => _v('backToApp');
  String get close => _v('close');
  String get setPin => _v('setPin');
  String get changePin => _v('changePin');
  String get removePin => _v('removePin');
  String get pinSet => _v('pinSet');
  String get pinRemoved => _v('pinRemoved');
  String get wrongPin => _v('wrongPin');
  String get biometricsUnavailable => _v('biometricsUnavailable');
  String get lockTimeout => _v('lockTimeout');
  String get immediately => _v('immediately');
  String get oneMinute => _v('oneMinute');
  String get fiveMinutes => _v('fiveMinutes');
  String get fifteenMinutes => _v('fifteenMinutes');
  String get errorGeneric => _v('errorGeneric');
  String get pinOn => _v('pinOn');
  String get pinOff => _v('pinOff');
  String get backgroundLock => _v('backgroundLock');
  String get createPin => _v('createPin');
  String get digitsHint => _v('digitsHint');
  String get save => _v('save');
  String get removePinQuestion => _v('removePinQuestion');
  String get remove => _v('remove');

  String themeLabel(String id) => switch (id) {
    'light' => _v('themeLight'),
    'dim' => _v('themeDim'),
    'midnight' => _v('themeMidnight'),
    'glass' => _v('themeGlass'),
    'sage' => _v('themeSage'),
    'blossom' => _v('themeBlossom'),
    _ => id,
  };

  String lockedThemeTitle(String theme) =>
      _v('lockedThemeTitle').replaceFirst('{theme}', theme);

  /// İngilizcede tekil/çoğul ayrımı vardır (1 note / 2 notes).
  /// Diğer dillerde tekil girdi çoğulla aynıdır.
  String notesCount(int count) =>
      _v(count == 1 ? 'notesCountOne' : 'notesCount')
          .replaceFirst('{count}', '$count');

  String backupReady(int days, int entries) =>
      _v('backupReady')
          .replaceFirst('{days}', '$days')
          .replaceFirst('{entries}', '$entries');

  String imported(int added, int duplicates, int conflicts) =>
      _v('imported')
          .replaceFirst('{added}', '$added')
          .replaceFirst('{duplicates}', '$duplicates')
          .replaceFirst('{conflicts}', '$conflicts');

  String retryIn(int seconds) =>
      _v('retryIn').replaceFirst('{seconds}', '$seconds');

  String get searchTitle => _v('searchTitle');
  String get searchPlaceholder => _v('searchPlaceholder');
  String get searchClear => _v('searchClear');
  String get searchNoQuery => _v('searchNoQuery');
  String searchNoResult(String query) =>
      _v('searchNoResult').replaceFirst('{query}', query);
  String get searchLoading => _v('searchLoading');
  String get loadMore => _v('loadMore');
  String get focusMode => _v('focusMode');
  String get goToDate => _v('goToDate');
  String get today => _v('today');
  String get todayBtn => _v('todayBtn');
  String get todayWord => _v('todayWord');
  String get returnWord => _v('returnWord');
  String get monthSummary => _v('monthSummary');
  String get selectYear => _v('selectYear');
  String get calendarPdfTemplate => _v('calendarPdfTemplate');

  String calendarPdfLabel(String month) =>
      calendarPdfTemplate.replaceFirst('{m}', month);
  String get pdfPreparing => _v('pdfPreparing');
  String get pdfError => _v('pdfError');

  String calendarDayNoteCount(int count) =>
      _v(count == 1 ? 'calendarDayNoteOne' : 'calendarDayNoteMany')
          .replaceFirst('{count}', '$count');
  String get calendarPhotoLabel => _v('calendarPhotoLabel');
  String get calendarSelected => _v('calendarSelected');
  String get calendarCurrentYear => _v('calendarCurrentYear');

  /// Zaman çizelgesi metinleri de tek sözlükten gelir; `TimelineStrings`
  /// yalnızca tarih biçimlendirme yardımcısıdır.
  String get timelineTitle => _v('timelineTitle');
  String timelineSubtitle(int count) =>
      _v('timelineSubtitle').replaceFirst('{count}', '$count');
  String get timelineEmpty => _v('timelineEmpty');

  String timelineTotalMemories(int count) =>
      _v(count == 1 ? 'timelineTotalOne' : 'timelineTotalMany')
          .replaceFirst('{count}', '$count');

  String totalMemories(int count) =>
      _v('totalMemories').replaceFirst('{count}', '$count');

  /// Vite `Intl.RelativeTimeFormat(lang, {numeric: "auto"})` yıl farkı.
  /// Yalnızca bulunulan yıldan farklı tarihlerde gösterilir.
  String relativeYear(int difference) {
    if (difference == 0) return '';
    final String abs = difference.abs().toString();
    return switch (_code) {
      'en' =>
        difference == -1
            ? 'last year'
            : difference == 1
            ? 'next year'
            : difference < 0
            ? '$abs years ago'
            : 'in $abs years',
      'de' =>
        difference == -1
            ? 'letztes Jahr'
            : difference == 1
            ? 'nächstes Jahr'
            : difference < 0
            ? 'vor $abs Jahren'
            : 'in $abs Jahren',
      'ja' =>
        difference == -1
            ? '昨年'
            : difference == 1
            ? '来年'
            : difference < 0
            ? '$abs 年前'
            : '$abs 年後',
      'ko' =>
        difference == -1
            ? '작년'
            : difference == 1
            ? '내년'
            : difference < 0
            ? '$abs년 전'
            : '$abs년 후',
      'zh' =>
        difference == -1
            ? '去年'
            : difference == 1
            ? '明年'
            : difference < 0
            ? '$abs年前'
            : '$abs年后',
      'pt' =>
        difference == -1
            ? 'ano passado'
            : difference == 1
            ? 'próximo ano'
            : difference < 0
            ? 'há $abs anos'
            : 'em $abs anos',
      _ =>
        difference == -1
            ? 'geçen yıl'
            : difference == 1
            ? 'gelecek yıl'
            : difference < 0
            ? '$abs yıl önce'
            : '$abs yıl sonra',
    };
  }

  // Vite OnboardingModal.jsx / createOnboardingSlides.jsx
  String get onboardingSkip => _v('onboardingSkip');
  String get onboardingNext => _v('onboardingNext');
  String get onboardingBack => _v('onboardingBack');
  String get onboardingStart => _v('onboardingStart');
  String get onboardingReturn => _v('onboardingReturn');
  String get onboardingSlide4Action => _v('onboardingSlide4Action');
  String get onboardingInspirationTitle => _v('onboardingInspirationTitle');

  /// Vite `dict.onboardingStep(cur, total)`.
  String onboardingStep(int current, int total) => switch (_code) {
    'en' => '$current of $total',
    'de' => '$current von $total',
    _ => '$current / $total',
  };

  String get onboardingDemoGrad => _v('onboardingDemoGrad');
  String get onboardingDemoCarGoal => _v('onboardingDemoCarGoal');
  String get onboardingDemoJob => _v('onboardingDemoJob');
  String get onboardingDemoOffice => _v('onboardingDemoOffice');
  String get onboardingDemoYesterday => _v('onboardingDemoYesterday');
  String get onboardingDemoTomorrow => _v('onboardingDemoTomorrow');
  String get onboardingDemoGo => _v('onboardingDemoGo');
  String get onboardingDemoFirst => _v('onboardingDemoFirst');
  String get onboardingDemoOffline => _v('onboardingDemoOffline');
  String get onboardingDemoQuestion => _v('onboardingDemoQuestion');
  String get onboardingDemoHint => _v('onboardingDemoHint');

  /// 4 slayt: başlık / açıklama / iki vurgu satırı.
  List<({String title, String desc, String badge1, String badge2})>
  get onboardingSlides =>
      <({String title, String desc, String badge1, String badge2})>[
        (
          title: _v('onboardingSlide1Title'),
          desc: _v('onboardingSlide1Desc'),
          badge1: _v('onboardingSlide1Badge1'),
          badge2: _v('onboardingSlide1Badge2'),
        ),
        (
          title: _v('onboardingSlide2Title'),
          desc: _v('onboardingSlide2Desc'),
          badge1: _v('onboardingSlide2Badge1'),
          badge2: _v('onboardingSlide2Badge2'),
        ),
        (
          title: _v('onboardingSlide3Title'),
          desc: _v('onboardingSlide3Desc'),
          badge1: _v('onboardingSlide3Badge1'),
          badge2: _v('onboardingSlide3Badge2'),
        ),
        (
          title: _v('onboardingSlide4Title'),
          desc: _v('onboardingSlide4Desc'),
          badge1: _v('onboardingSlide4Badge1'),
          badge2: _v('onboardingSlide4Badge2'),
        ),
      ];

  /// 4 ilham çipi: etiket + doldurulacak metin (ikon Material ikon ailesinden gelir).
  List<({String label, String text})> get onboardingPrompts =>
      <({String label, String text})>[
        (
          label: _v('onboardingPromptJobLabel'),
          text: _v('onboardingPromptJobText'),
        ),
        (
          label: _v('onboardingPromptGradLabel'),
          text: _v('onboardingPromptGradText'),
        ),
        (
          label: _v('onboardingPromptHomeLabel'),
          text: _v('onboardingPromptHomeText'),
        ),
        (
          label: _v('onboardingPromptTripLabel'),
          text: _v('onboardingPromptTripText'),
        ),
      ];

  // Tek tek ilham etiketleri (Vite `onboardingPrompt*Label`).
  String get onboardingPromptJobLabel => _v('onboardingPromptJobLabel');
  String get onboardingPromptGradLabel => _v('onboardingPromptGradLabel');
  String get onboardingPromptHomeLabel => _v('onboardingPromptHomeLabel');
  String get onboardingPromptTripLabel => _v('onboardingPromptTripLabel');

  // Vite SponsoredAdCard.jsx / reviewPrompt.js
  String get sponsored => _v('sponsored');
  String get sponsoredContentLabel => _v('sponsoredContentLabel');
  String get sponsoredTitle => _v('sponsoredTitle');
  String get sponsoredDesc => _v('sponsoredDesc');
  String get reviewTitle => _v('reviewTitle');
  String get reviewDesc => _v('reviewDesc');
  String get reviewAccept => _v('reviewAccept');
  String get reviewDecline => _v('reviewDecline');

  // PRD v3 §8 — tek seferlik eski veri geçiş ekranı.
  String get migrationChecking => _v('migrationChecking');
  String get migrationImporting => _v('migrationImporting');
  String get migrationFailed => _v('migrationFailed');
  String get migrationSuccess => _v('migrationSuccess');
  String migrationReadError(String error) =>
      _v('migrationReadError').replaceFirst('{error}', error);
  String get migrationBackupHint => _v('migrationBackupHint');
  String get migrationRecoveryHelp => _v('migrationRecoveryHelp');
  String get migrationContinue => _v('migrationContinue');
  String get migrationHeaderSubtitle => _v('migrationHeaderSubtitle');
  String migrationProgress(int current, int total) =>
      _v('migrationProgress')
          .replaceFirst('{current}', '$current')
          .replaceFirst('{total}', '$total');
  String migrationElapsed(int seconds) =>
      _v('migrationElapsed').replaceFirst('{seconds}', '$seconds');
  String get migrationCancelled => _v('migrationCancelled');
  String get migrationExitTitle => _v('migrationExitTitle');
  String get migrationExitDesc => _v('migrationExitDesc');
  String get migrationStop => _v('migrationStop');
  String get migrationPinConflictTitle => _v('migrationPinConflictTitle');
  String get migrationPinConflictDesc => _v('migrationPinConflictDesc');
  String get migrationPinHttps => _v('migrationPinHttps');
  String get migrationPinHttp => _v('migrationPinHttp');
  String migrationPinConflictNotice(String source) =>
      _v('migrationPinConflictNotice').replaceFirst('{source}', source);
  String get reminderDailyTime => _v('reminderDailyTime');
  String get reminderPastTime => _v('reminderPastTime');
  String get reminderTimeDialogTitle => _v('reminderTimeDialogTitle');
}
