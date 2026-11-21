import 'app_locale.dart';
import 'locale_row.dart';

/// PRD v3 §11 — tüm kullanıcı metinleri 7 dilde.
///
/// `dateKey` her dilde `YYYY-MM-DD` kalır; yalnızca gösterim ve metinler
/// değişir. Bilinmeyen dil kodu güvenli biçimde Türkçe'ye düşer.
class AppStrings {
  const AppStrings(this.language);

  final String language;

  static const AppStrings tr = AppStrings('tr');

  int get _index => AppLocale.index(language);

  /// Bölge kodları ve bilinmeyen diller için tek normalizasyon kaynağı.
  String get _code => AppLocale.canonical(language);

  String _v(String key) {
    for (final _Row row in _rows) {
      if (row.key == key) return row.values[_index];
    }
    throw StateError('Eksik çeviri anahtarı: $key');
  }

  /// Testler ve bakım için tüm anahtarlar.
  static List<String> get keys => _rows.map((_Row r) => r.key).toList();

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
  String get previewEnded => _v('previewEnded');
  String get offlineStorageNotice => _v('offlineStorageNotice');
  String get pinActiveStatus => _v('pinActiveStatus');
  String get pinInactiveStatus => _v('pinInactiveStatus');
  String get copy => _v('copy');
  String get copySuccess => _v('copySuccess');
  String get edit => _v('edit');
  String get cardColor => _v('cardColor');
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
  String get sageTheme => _v('sageTheme');
  String get blossomTheme => _v('blossomTheme');
  String get rewardBody => _v('rewardBody');
  String get themeLockedMessage => _v('themeLockedMessage');
  String get rewardGranted => _v('rewardGranted');
  String get cancel => _v('cancel');
  String get watchReward => _v('watchReward');
  String get rewardFailed => _v('rewardFailed');
  String get composerHint => _v('composerHint');
  String get inspiration => _v('inspiration');
  String get randomMemory => _v('randomMemory');
  String get attachFile => _v('attachFile');
  String get photoAttached => _v('photoAttached');
  String get send => _v('send');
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
  String notesCount(int count) => _v(
    count == 1 ? 'notesCountOne' : 'notesCount',
  ).replaceFirst('{count}', '$count');

  String backupReady(int days, int entries) => _v(
    'backupReady',
  ).replaceFirst('{days}', '$days').replaceFirst('{entries}', '$entries');

  String imported(int added, int duplicates, int conflicts) => _v('imported')
      .replaceFirst('{added}', '$added')
      .replaceFirst('{duplicates}', '$duplicates')
      .replaceFirst('{conflicts}', '$conflicts');

  String retryIn(int seconds) =>
      _v('retryIn').replaceFirst('{seconds}', '$seconds');

  String get searchTitle => _v('searchTitle');
  String get searchPlaceholder => _v('searchPlaceholder');
  String get searchNoQuery => _v('searchNoQuery');
  String searchNoResult(String query) =>
      _v('searchNoResult').replaceFirst('{query}', query);
  String get searchLoading => _v('searchLoading');
  String get loadMore => _v('loadMore');
  String get goToDate => _v('goToDate');
  String get today => _v('today');
  String get todayBtn => _v('todayBtn');
  String get todayWord => _v('todayWord');
  String get returnWord => _v('returnWord');
  String get monthSummary => _v('monthSummary');
  String get selectYear => _v('selectYear');
  String get calendarHint => _v('calendarHint');
  String get calendarPdfTemplate => _v('calendarPdfTemplate');

  String calendarPdfLabel(String month) =>
      calendarPdfTemplate.replaceFirst('{m}', month);
  String get pdfPreparing => _v('pdfPreparing');
  String get pdfError => _v('pdfError');

  String calendarDayNoteCount(int count) => _v(
    count == 1 ? 'calendarDayNoteOne' : 'calendarDayNoteMany',
  ).replaceFirst('{count}', '$count');
  String get calendarPhotoLabel => _v('calendarPhotoLabel');
  String get calendarSelected => _v('calendarSelected');
  String get calendarCurrentYear => _v('calendarCurrentYear');

  /// Zaman çizelgesi metinleri de tek sözlükten gelir; `TimelineStrings`
  /// yalnızca tarih biçimlendirme yardımcısıdır.
  String get timelineTitle => _v('timelineTitle');
  String timelineSubtitle(int count) =>
      _v('timelineSubtitle').replaceFirst('{count}', '$count');
  String get timelineEmpty => _v('timelineEmpty');

  String timelineTotalMemories(int count) => _v(
    count == 1 ? 'timelineTotalOne' : 'timelineTotalMany',
  ).replaceFirst('{count}', '$count');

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

  /// 4 ilham çipi: ikon + etiket + doldurulacak metin.
  List<({String icon, String label, String text})> get onboardingPrompts =>
      <({String icon, String label, String text})>[
        (
          icon: '💼',
          label: _v('onboardingPromptJobLabel'),
          text: _v('onboardingPromptJobText'),
        ),
        (
          icon: '🎓',
          label: _v('onboardingPromptGradLabel'),
          text: _v('onboardingPromptGradText'),
        ),
        (
          icon: '🔑',
          label: _v('onboardingPromptHomeLabel'),
          text: _v('onboardingPromptHomeText'),
        ),
        (
          icon: '✈️',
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
  String get migrationContinue => _v('migrationContinue');
  String get migrationHeaderSubtitle => _v('migrationHeaderSubtitle');
}

typedef _Row = LocaleRow;

/// Sıra: key, tr, en, de, ja, ko, zh, pt — [LocaleRow] / [AppLocale] ile aynı.
const List<_Row> _rows = <_Row>[
  _Row(
    'settings',
    'Ayarlar',
    'Settings',
    'Einstellungen',
    '設定',
    '설정',
    '设置',
    'Configurações',
  ),
  _Row('theme', 'Tema', 'Theme', 'Design', 'テーマ', '테마', '主题', 'Tema'),
  _Row(
    'premium',
    'Premium',
    'Premium',
    'Premium',
    'プレミアム',
    '프리미엄',
    '高级版',
    'Premium',
  ),
  _Row('language', 'Dil', 'Language', 'Sprache', '言語', '언어', '语言', 'Idioma'),
  _Row(
    'security',
    'Güvenlik',
    'Security',
    'Sicherheit',
    'セキュリティ',
    '보안',
    '安全',
    'Segurança',
  ),
  _Row('buy', 'Satın al', 'Buy', 'Kaufen', '購入', '구매', '购买', 'Comprar'),
  _Row(
    'restorePurchases',
    'Satın alımları geri yükle',
    'Restore purchases',
    'Käufe wiederherstellen',
    '購入を復元',
    '구매 복원',
    '恢复购买',
    'Restaurar compras',
  ),
  _Row(
    'purchased',
    'Satın alındı',
    'Purchased',
    'Gekauft',
    '購入済み',
    '구매 완료',
    '已购买',
    'Comprado',
  ),
  _Row(
    'sageTheme',
    'Adaçayı teması',
    'Sage theme',
    'Salbei-Design',
    'セージテーマ',
    '세이지 테마',
    '鼠尾草主题',
    'Floresta',
  ),
  _Row(
    'blossomTheme',
    'Sakura teması',
    'Sakura theme',
    'Kirschblüten-Design',
    'さくらテーマ',
    '벚꽃 테마',
    '樱花主题',
    'Flor de Cerejeira',
  ),
  _Row(
    'themeLockedMessage',
    'Bu tema kilitli',
    'This theme is locked',
    'Dieses Design ist gesperrt',
    'このテーマはロックされています',
    '이 테마는 잠겨 있습니다',
    '此主题已锁定',
    'Este tema está bloqueado',
  ),
  _Row(
    'rewardGranted',
    '7 günlük tema ödülü kazanıldı',
    '7-day theme reward earned',
    '7-Tage-Design-Belohnung erhalten',
    '7日間のテーマ報酬を獲得しました',
    '7일 테마 보상을 받았습니다',
    '已获得 7 天主题奖励',
    'O tema foi desbloqueado por 7 dias.',
  ),
  _Row(
    'lockedThemeTitle',
    '{theme} kilitli',
    '{theme} is locked',
    '{theme} ist gesperrt',
    '{theme} はロックされています',
    '{theme}이(가) 잠겨 있습니다',
    '{theme} 已锁定',
    '{theme} bloqueado',
  ),
  _Row(
    'rewardBody',
    '1 rewarded reklam → 7 gün erişim. Satın alma kalıcıdır.',
    '1 rewarded ad → 7 days access. Purchase is permanent.',
    '1 Belohnungsad → 7 Tage Zugang. Der Kauf ist dauerhaft.',
    '報酬広告1回 → 7日間アクセス。購入は永続です。',
    '보상 광고 1회 → 7일 이용. 구매는 영구합니다.',
    '观看1次奖励广告 → 7天访问。购买为永久。',
    '1 anúncio recompensado → 7 dias de acesso. A compra é permanente.',
  ),
  _Row(
    'cancel',
    'Vazgeç',
    'Cancel',
    'Abbrechen',
    'キャンセル',
    '취소',
    '取消',
    'Cancelar',
  ),
  _Row(
    'watchReward',
    'Reklamı izle',
    'Watch ad',
    'Werbung ansehen',
    '広告を見る',
    '광고 보기',
    '观看广告',
    'Assistir anúncio',
  ),
  _Row(
    'rewardFailed',
    'Ödül reklamı tamamlanamadı',
    'Rewarded ad could not be completed',
    'Belohnungsad konnte nicht abgeschlossen werden',
    '報酬広告を完了できませんでした',
    '보상 광고를 완료할 수 없습니다',
    '奖励广告未能完成',
    'Não foi possível carregar o anúncio em vídeo. Tente novamente.',
  ),
  _Row(
    'composerHint',
    'Bugüne bir not bırak...',
    'Write something...',
    'Etwas schreiben...',
    'メモを書く...',
    '메모를 쓰세요...',
    '写点什么...',
    'Escreva uma memória...',
  ),
  _Row(
    'inspiration',
    'İlham Al',
    'Get inspired',
    'Inspiration',
    'インスピレーション',
    '영감 받기',
    '获取灵感',
    'Obter inspiração',
  ),
  _Row(
    'randomMemory',
    'Rastgele Bir Anı',
    'Random Memory',
    'Zufällige Erinnerung',
    'ランダムな思い出',
    '랜덤 추억',
    '随机回忆',
    'Memória Aleatória',
  ),
  _Row(
    'attachFile',
    'Dosya Ekle',
    'Add file',
    'Datei hinzufügen',
    'ファイルを追加',
    '파일 추가',
    '添加文件',
    'Anexar Arquivo',
  ),
  _Row('send', 'Gönder', 'Send', 'Senden', '送信', '보내기', '发送', 'Enviar'),
  _Row('deleteEntry', 'Sil', 'Delete', 'Löschen', '削除', '삭제', '删除', 'Excluir'),
  _Row(
    'timeline',
    'Zaman Çizelgesi',
    'Timeline',
    'Zeitstrahl',
    'タイムライン',
    '타임라인',
    '时间线',
    'Linha do Tempo',
  ),
  _Row(
    'dicePrompt1',
    'Bugün seni en çok ne mutlu etti?',
    'What made you happiest today?',
    'Was hat dich heute am meisten erfreut?',
    '今日一番嬉しかったことは？',
    '오늘 가장 행복했던 일은?',
    '今天最让你开心的是什么？',
    'O que te deixou mais feliz hoje?',
  ),
  _Row(
    'dicePrompt2',
    'Bugün öğrendiğin en güzel şey neydi?',
    'What is the nicest thing you learned today?',
    'Was war das Schönste, was du heute gelernt hast?',
    '今日学んだ一番素敵なことは？',
    '오늘 배운 가장 멋진 것은?',
    '今天学到的最美的事情是什么？',
    'Qual foi a coisa mais bonita que você aprendeu hoje?',
  ),
  _Row(
    'dicePrompt3',
    'Bugün kime minnettarsın?',
    'Who are you grateful to today?',
    'Wem bist du heute dankbar?',
    '今日誰に感謝していますか？',
    '오늘 누구에게 감사하나요?',
    '今天你感谢谁？',
    'A quem você é grato hoje?',
  ),
  _Row(
    'dicePrompt4',
    'Bugünün en unutulmaz anı hangisiydi?',
    'What was today’s most memorable moment?',
    'Was war der unvergesslichste Moment heute?',
    '今日の一番忘れられない瞬間は？',
    '오늘 가장 기억에 남는 순간은?',
    '今天最难忘的时刻是什么？',
    'Qual foi o momento mais memorável de hoje?',
  ),
  _Row(
    'dicePrompt5',
    'Kendine bugün için küçük bir not yaz...',
    'Write a little note to yourself for today...',
    'Schreib dir heute eine kleine Notiz...',
    '今日の自分へ小さなメモを書こう...',
    '오늘의 나에게 작은 메모를 남겨보세요...',
    '给今天的自己写一张小纸条…',
    'Escreva uma pequena nota para você hoje...',
  ),
  _Row(
    'emptyPrompt',
    'Bugün neyi hatırlamak istersin?',
    'What would you like to remember today?',
    'Woran möchtest du dich heute erinnern?',
    '今日何を思い出したいですか？',
    '오늘 무엇을 기억하고 싶으신가요?',
    '今天你想记住什么？',
    'O que foi mais importante para você hoje?',
  ),
  _Row(
    'emptyText',
    'Henüz anı yok',
    'No memories yet',
    'Noch keine Erinnerungen',
    '思い出はまだありません',
    '아직 추억이 없습니다',
    '暂无回忆',
    'Nenhuma memória ainda',
  ),
  _Row(
    'noEntries',
    'Henüz kayıt yok',
    'No entries yet',
    'Noch keine Einträge',
    'まだ記録がありません',
    '아직 기록이 없습니다',
    '暂无记录',
    'Nenhuma memória ainda',
  ),
  _Row(
    'notesCount',
    '{count} not',
    '{count} notes',
    '{count} Notizen',
    '{count}件のメモ',
    '{count}개 메모',
    '{count} 条笔记',
    '{count} memória(s)',
  ),
  _Row(
    'notesCountOne',
    '{count} not',
    '{count} note',
    '{count} Notiz',
    '{count}件のメモ',
    '{count}개 메모',
    '{count} 条笔记',
    '{count} memória',
  ),
  _Row(
    'saved',
    'Not kaydedildi',
    'Note saved',
    'Notiz gespeichert',
    'メモを保存しました',
    '메모를 저장했습니다',
    '已保存笔记',
    'Salvo',
  ),
  _Row(
    'deleted',
    'Not silindi',
    'Note deleted',
    'Notiz gelöscht',
    'メモを削除しました',
    '메모를 삭제했습니다',
    '已删除笔记',
    'Nota excluída',
  ),
  _Row(
    'lockedTitle',
    'Memoria kilitli',
    'Memoria is locked',
    'Memoria ist gesperrt',
    'Memoria はロックされています',
    'Memoria가 잠겨 있습니다',
    'Memoria 已锁定',
    'Memoria bloqueada',
  ),
  _Row(
    'unlock',
    'Kilidi aç',
    'Unlock',
    'Entsperren',
    'ロックを解除',
    '잠금 해제',
    '解锁',
    'Desbloquear',
  ),
  _Row(
    'biometric',
    'Biyometri',
    'Biometrics',
    'Biometrie',
    '生体認証',
    '생체 인식',
    '生物识别',
    'Biometria',
  ),
  _Row('deleteKey', 'Sil', 'Delete', 'Löschen', '削除', '삭제', '删除', 'Excluir'),
  _Row(
    'retryIn',
    '{seconds} sn sonra tekrar dene',
    'Try again in {seconds} s',
    'In {seconds} s erneut versuchen',
    '{seconds}秒後に再試行',
    '{seconds}초 후 다시 시도',
    '{seconds} 秒后重试',
    'Tente novamente em {seconds} s',
  ),
  _Row(
    'crashTitle',
    'Bir Şeyler Ters Gitti',
    'Something Went Wrong',
    'Etwas ist schiefgelaufen',
    '問題が発生しました',
    '문제가 발생했습니다',
    '出现了问题',
    'Algo deu errado',
  ),
  _Row(
    'copyDetails',
    'Hata Detayını Kopyala',
    'Copy Error Details',
    'Fehlerdetails kopieren',
    'エラー詳細をコピー',
    '오류 세부 정보 복사',
    '复制错误详情',
    'Copiar detalhes do erro',
  ),
  _Row(
    'startSafeMode',
    'Güvenli Modda Başlat',
    'Start in Safe Mode',
    'Im abgesicherten Modus starten',
    'セーフモードで起動',
    '안전 모드로 시작',
    '以安全模式启动',
    'Iniciar em modo seguro',
  ),
  _Row(
    'copied',
    'Hata detayları kopyalandı',
    'Error details copied',
    'Fehlerdetails kopiert',
    'エラー詳細をコピーしました',
    '오류 세부 정보를 복사했습니다',
    '已复制错误详情',
    'Copiado',
  ),
  _Row(
    'safeModeTitle',
    'Güvenli Mod',
    'Safe Mode',
    'Abgesicherter Modus',
    'セーフモード',
    '안전 모드',
    '安全模式',
    'Modo seguro',
  ),
  _Row(
    'safeModeBody',
    'Yalnızca görsel tercihler sıfırlandı. Notların, PIN\'in ve satın alımların korundu.',
    'Only visual preferences were reset. Your notes, PIN and purchases were preserved.',
    'Nur visuelle Einstellungen wurden zurückgesetzt. Notizen, PIN und Käufe wurden bewahrt.',
    '表示設定のみリセットしました。メモ、PIN、購入は保持されています。',
    '시각 설정만 초기화했습니다. 메모, PIN, 구매는 유지되었습니다.',
    '仅重置了外观设置。笔记、PIN 和购买均已保留。',
    'O modo seguro redefine apenas tema, idioma, som e preferências de anúncios; notas, fotos e PIN são preservados.',
  ),
  _Row(
    'backToApp',
    'Uygulamaya dön',
    'Back to app',
    'Zurück zur App',
    'アプリに戻る',
    '앱으로 돌아가기',
    '返回应用',
    'Voltar ao aplicativo',
  ),
  _Row('close', 'Kapat', 'Close', 'Schließen', '閉じる', '닫기', '关闭', 'Fechar'),
  _Row(
    'setPin',
    'PIN ayarla',
    'Set PIN',
    'PIN festlegen',
    'PIN を設定',
    'PIN 설정',
    '设置 PIN',
    'Definir PIN',
  ),
  _Row(
    'changePin',
    'PIN\'i değiştir',
    'Change PIN',
    'PIN ändern',
    'PIN を変更',
    'PIN 변경',
    '更改 PIN',
    'Alterar PIN',
  ),
  _Row(
    'removePin',
    'PIN\'i kaldır',
    'Remove PIN',
    'PIN entfernen',
    'PIN を削除',
    'PIN 제거',
    '移除 PIN',
    'Remover Bloqueio PIN',
  ),
  _Row(
    'pinSet',
    'PIN ayarlandı',
    'PIN set',
    'PIN festgelegt',
    'PIN を設定しました',
    'PIN이 설정되었습니다',
    '已设置 PIN',
    'Bloqueio por PIN ativado! ✅',
  ),
  _Row(
    'pinRemoved',
    'PIN kaldırıldı',
    'PIN removed',
    'PIN entfernt',
    'PIN を削除しました',
    'PIN이 제거되었습니다',
    '已移除 PIN',
    'Bloqueio por PIN removido! 🔓',
  ),
  _Row(
    'wrongPin',
    'Yanlış PIN',
    'Wrong PIN',
    'Falscher PIN',
    'PIN が正しくありません',
    'PIN이 올바르지 않습니다',
    'PIN 错误',
    'Senha incorreta! Tente novamente. ❌',
  ),
  _Row(
    'biometricsUnavailable',
    'Biyometri kullanılamıyor',
    'Biometrics unavailable',
    'Biometrie nicht verfügbar',
    '生体認証を利用できません',
    '생체 인식을 사용할 수 없습니다',
    '无法使用生物识别',
    'Biometria indisponível',
  ),
  _Row(
    'lockTimeout',
    'Kilit süresi',
    'Lock timeout',
    'Sperrzeit',
    'ロック時間',
    '잠금 시간',
    '锁定时间',
    'Tempo limite de bloqueio',
  ),
  _Row(
    'immediately',
    'Hemen',
    'Immediately',
    'Sofort',
    'すぐに',
    '즉시',
    '立即',
    'Imediatamente',
  ),
  _Row(
    'oneMinute',
    '1 dakika',
    '1 minute',
    '1 Minute',
    '1分',
    '1분',
    '1 分钟',
    '1 minuto',
  ),
  _Row(
    'fiveMinutes',
    '5 dakika',
    '5 minutes',
    '5 Minuten',
    '5分',
    '5분',
    '5 分钟',
    '5 minutos',
  ),
  _Row(
    'fifteenMinutes',
    '15 dakika',
    '15 minutes',
    '15 Minuten',
    '15分',
    '15분',
    '15 分钟',
    '15 minutos',
  ),
  _Row(
    'errorGeneric',
    'Beklenmeyen bir hata oluştu',
    'An unexpected error occurred',
    'Ein unerwarteter Fehler ist aufgetreten',
    '予期しないエラーが発生しました',
    '예기치 않은 오류가 발생했습니다',
    '发生了意外错误',
    'Ocorreu um erro inesperado. Suas notas estão seguras.',
  ),
  _Row(
    'pinOn',
    'PIN kilidi açık',
    'PIN lock on',
    'PIN-Sperre aktiv',
    'PIN ロック有効',
    'PIN 잠금 켜짐',
    'PIN 锁定已开启',
    'Bloqueio PIN ativado',
  ),
  _Row(
    'pinOff',
    'PIN kilidi kapalı',
    'PIN lock off',
    'PIN-Sperre inaktiv',
    'PIN ロック無効',
    'PIN 잠금 꺼짐',
    'PIN 锁定已关闭',
    'Bloqueio PIN desativado',
  ),
  _Row(
    'backgroundLock',
    'Arka plan kilidi',
    'Background lock',
    'Sperre im Hintergrund',
    'バックグラウンドロック',
    '백그라운드 잠금',
    '后台锁定',
    'Bloqueio em segundo plano',
  ),
  _Row(
    'createPin',
    'PIN oluştur',
    'Create PIN',
    'PIN erstellen',
    'PIN を作成',
    'PIN 만들기',
    '创建 PIN',
    'Defina um novo PIN',
  ),
  _Row(
    'digitsHint',
    '4-8 rakam',
    '4-8 digits',
    '4-8 Ziffern',
    '4〜8 桁',
    '4-8자리',
    '4-8 位数字',
    '4–8 dígitos',
  ),
  _Row('save', 'Kaydet', 'Save', 'Speichern', '保存', '저장', '保存', 'Salvar'),
  _Row(
    'removePinQuestion',
    'PIN kaldırılsın mı?',
    'Remove PIN?',
    'PIN entfernen?',
    'PIN を削除しますか？',
    'PIN을 제거할까요?',
    '移除 PIN？',
    'Remover PIN?',
  ),
  _Row('remove', 'Kaldır', 'Remove', 'Entfernen', '削除', '제거', '移除', 'Remover'),
  _Row('themeLight', 'Açık', 'Light', 'Hell', 'ライト', '라이트', '浅色', 'Claro'),
  _Row('themeDim', 'Loş', 'Dim', 'Dunkel', 'ディム', '디움', '暗色', 'Suave'),
  _Row(
    'themeMidnight',
    'Gece',
    'Midnight',
    'Mitternacht',
    'ミッドナイト',
    '미드나이트',
    '午夜',
    'Meia-noite',
  ),
  _Row(
    'themeGlass',
    'Fildişi',
    'Ivory',
    'Elfenbein',
    'アイボリー',
    '아이보리',
    '象牙',
    'Marfim',
  ),
  _Row(
    'themeSage',
    'Orman',
    'Forest',
    'Waldgrün',
    'フォレスト',
    '숲',
    '森林',
    'Floresta',
  ),
  _Row(
    'themeBlossom',
    'Kiraz Çiçeği',
    'Blossom',
    'Kirschblüte',
    '桜',
    '벚꽃',
    '樱花',
    'Flor de Cerejeira',
  ),
  _Row(
    'backupReady',
    'Yedek hazır: {days} gün, {entries} not',
    'Backup ready: {days} days, {entries} notes',
    'Backup bereit: {days} Tage, {entries} Notizen',
    'バックアップ準備完了: {days}日、{entries}件',
    '백업 준비 완료: {days}일, {entries}개 메모',
    '备份就绪：{days} 天，{entries} 条笔记',
    'Backup pronto: {days} dias, {entries} notas',
  ),
  _Row(
    'imported',
    'Aktarıldı: {added} yeni, {duplicates} tekrar, {conflicts} çakışma',
    'Imported: {added} new, {duplicates} duplicates, {conflicts} conflicts',
    'Importiert: {added} neu, {duplicates} doppelt, {conflicts} Konflikte',
    'インポート完了: 新規 {added} 件、重複 {duplicates} 件、競合 {conflicts} 件',
    '가져오기 완료: 새 항목 {added}개, 중복 {duplicates}개, 충돌 {conflicts}개',
    '已导入：新增 {added} 条，重复 {duplicates} 条，冲突 {conflicts} 条',
    'Importado: {added} novas, {duplicates} duplicatas, {conflicts} conflitos',
  ),
  _Row(
    'photoAttached',
    'Fotoğraf eklendi',
    'Photo attached',
    'Foto hinzugefügt',
    '写真を追加しました',
    '사진 첨부됨',
    '已添加照片',
    'Foto anexada',
  ),
  _Row(
    'searchTitle',
    'Arama Sonuçları',
    'Search Results',
    'Suchergebnisse',
    '検索結果',
    '검색 결과',
    '搜索结果',
    'Resultados da Pesquisa',
  ),
  _Row(
    'searchPlaceholder',
    'Notlarda ara...',
    'Search memories...',
    'Notizen durchsuchen...',
    'メモを検索...',
    '메모 검색...',
    '搜索笔记...',
    'Pesquisar nas memórias...',
  ),
  _Row(
    'searchNoQuery',
    'Aramak için bir anahtar kelime yazın',
    'Type a keyword to search',
    'Geben Sie einen Suchbegriff ein',
    '検索キーワードを入力してください',
    '검색어를 입력하세요',
    '请输入搜索关键词',
    'Digite a palavra-chave que deseja pesquisar',
  ),
  _Row(
    'searchNoResult',
    '"{query}" için sonuç bulunamadı',
    'No results found for "{query}"',
    'Keine Ergebnisse für „{query}“',
    '「{query}」の結果が見つかりません',
    '"{query}"에 대한 결과가 없습니다',
    '未找到“{query}”的结果',
    'Nenhum resultado encontrado para "{query}"',
  ),
  _Row(
    'searchLoading',
    'Anılar yükleniyor...',
    'Loading memories...',
    'Erinnerungen werden geladen...',
    '思い出を読み込み中...',
    '추억을 불러오는 중...',
    '正在加载回忆...',
    'Carregando memórias…',
  ),
  _Row(
    'loadMore',
    'Daha fazla yükle',
    'Load more',
    'Mehr laden',
    'さらに読み込む',
    '더 불러오기',
    '加载更多',
    'Carregar mais',
  ),
  _Row(
    'totalMemories',
    '{count} anı',
    '{count} memories',
    '{count} Erinnerungen',
    '{count} 件の思い出',
    '{count}개의 추억',
    '{count} 条回忆',
    '{count} memória(s)',
  ),
  _Row(
    'goToDate',
    'Tarihe Git',
    'Go to Date',
    'Gehe zu Datum',
    '日付へ移動',
    '날짜로 이동',
    '跳转到日期',
    'Ir para Data',
  ),
  _Row('today', 'Bugün', 'Today', 'Heute', '今日', '오늘', '今天', 'Hoje'),
  _Row(
    'todayBtn',
    'Bugüne Dön',
    'Go to Today',
    'Zu Heute',
    '今日へ戻る',
    '오늘로 이동',
    '回到今天',
    'Ir para Hoje',
  ),
  _Row('todayWord', 'BUGÜN', 'TODAY', 'HEUTE', '今日', '오늘', '今天', 'HOJE'),
  _Row('returnWord', 'DÖN', 'BACK', 'ZURÜCK', '戻る', '이동', '返回', 'VOLTAR'),
  _Row(
    'monthSummary',
    'Aylık Akış',
    'Monthly Summary',
    'Monatsansicht',
    '月間表示',
    '월별 보기',
    '月度视图',
    'Resumo Mensal',
  ),
  _Row(
    'selectYear',
    'Yıl seç',
    'Select year',
    'Jahr wählen',
    '年を選択',
    '연도 선택',
    '选择年份',
    'Selecionar ano',
  ),
  _Row(
    'calendarHint',
    'Ay değiştirmek için yana, yıl değiştirmek için yukarı/aşağı kaydırın',
    'Swipe sideways for month, up/down for year',
    'Seitlich wischen für Monat, hoch/runter für Jahr',
    '横スワイプで月、上下スワイプで年',
    '좌우로 밀어 월, 위아래로 밀어 연도',
    '左右滑动切换月份，上下滑动切换年份',
    'Deslize para os lados para o mês, cima/baixo para o ano',
  ),
  _Row(
    'calendarPdfTemplate',
    '{m} İndir (PDF)',
    'Download {m} (PDF)',
    '{m} herunterladen (PDF)',
    '{m}をダウンロード (PDF)',
    '{m} 다운로드 (PDF)',
    '下载 {m} (PDF)',
    'Baixar {m} (PDF)',
  ),
  _Row(
    'pdfPreparing',
    'PDF hazırlanıyor...',
    'Preparing PDF...',
    'PDF wird vorbereitet...',
    'PDFを準備中...',
    'PDF 준비 중...',
    '正在准备 PDF...',
    'Preparando PDF...',
  ),
  _Row(
    'pdfError',
    'PDF oluşturulamadı. Lütfen tekrar deneyin.',
    "Couldn't create the PDF. Please try again.",
    'PDF konnte nicht erstellt werden. Bitte erneut versuchen.',
    'PDFを作成できませんでした。もう一度お試しください。',
    'PDF를 만들 수 없습니다. 다시 시도해 주세요.',
    '无法创建 PDF，请重试。',
    'Não foi possível criar o PDF. Tente novamente.',
  ),
  _Row(
    'calendarDayNoteOne',
    '1 anı',
    '1 memory',
    '1 Erinnerung',
    '1件の思い出',
    '1개 추억',
    '1 条回忆',
    '1 memória',
  ),
  _Row(
    'calendarDayNoteMany',
    '{count} anı',
    '{count} memories',
    '{count} Erinnerungen',
    '{count}件の思い出',
    '{count}개 추억',
    '{count} 条回忆',
    '{count} memórias',
  ),
  _Row(
    'calendarPhotoLabel',
    'Fotoğraflı anı',
    'Memory with photo',
    'Erinnerung mit Foto',
    '写真付きの思い出',
    '사진이 있는 추억',
    '带照片的回忆',
    'Memória com foto',
  ),
  _Row(
    'calendarSelected',
    'Seçili',
    'Selected',
    'Ausgewählt',
    '選択済み',
    '선택됨',
    '已选择',
    'Selecionado',
  ),
  _Row(
    'calendarCurrentYear',
    'Bu yıl',
    'This year',
    'Dieses Jahr',
    '今年',
    '올해',
    '今年',
    'Este ano',
  ),
  _Row(
    'timelineTitle',
    'Özet Akışı',
    'Summary Timeline',
    'Zeitleiste',
    'タイムライン',
    '타임라인',
    '时间线',
    'Linha do Tempo',
  ),
  _Row(
    'timelineSubtitle',
    'Toplam {count} anı listeleniyor',
    'Total of {count} memories listed',
    'Insgesamt {count} Erinnerungen',
    '合計 {count} 件の思い出',
    '총 {count}개의 추억',
    '共 {count} 条回忆',
    'Total de {count} memórias listadas',
  ),
  _Row(
    'timelineEmpty',
    'Henüz anı yok',
    'No memories yet',
    'Noch keine Erinnerungen',
    '思い出はまだありません',
    '아직 추억이 없습니다',
    '暂无回忆',
    'Nenhuma memória ainda',
  ),
  _Row(
    'timelineTotalOne',
    '1 anı',
    '1 memory',
    '1 Erinnerung',
    '1 件の思い出',
    '1개의 추억',
    '1 条回忆',
    '1 memória',
  ),
  _Row(
    'timelineTotalMany',
    '{count} anı',
    '{count} memories',
    '{count} Erinnerungen',
    '{count} 件の思い出',
    '{count}개의 추억',
    '{count} 条回忆',
    '{count} memórias',
  ),
  _Row(
    'settingsAppearance',
    'Görünüm & Dil',
    'Appearance & Language',
    'Darstellung & Sprache',
    '外観と言語',
    '화면 및 언어',
    '外观与语言',
    'Aparência e Idioma',
  ),
  _Row(
    'settingsSensory',
    'Duyusal Deneyim',
    'Sensory & Feedback',
    'Feedback & Haptik',
    '効果音と振動',
    '소리 및 햅틱',
    '声音与触感',
    'Experiência Sensorial',
  ),
  _Row(
    'settingsSecurity',
    'Gizlilik & Güvenlik',
    'Privacy & Security',
    'Datenschutz & Sicherheit',
    'プライバシーとセキュリティ',
    '개인정보 및 보안',
    '隐私与安全',
    'Privacidade e Segurança',
  ),
  _Row(
    'settingsAbout',
    'Yardım ve Hakkında',
    'Help & About',
    'Hilfe & Über die App',
    'ヘルプ・アプリ情報',
    '도움말 및 앱 정보',
    '帮助与应用信息',
    'Ajuda e Sobre',
  ),
  _Row(
    'settingsMoreOptions',
    'Diğer seçenekler',
    'More options',
    'Weitere Optionen',
    'その他の設定',
    '더 많은 옵션',
    '更多选项',
    'Mais opções',
  ),
  _Row(
    'soundLabel',
    'Kart Kaydırma Sesi',
    'Card Swipe Sound',
    'Kartenton',
    '効果音',
    '효과음',
    '音效',
    'Efeito Sonoro',
  ),
  _Row(
    'hapticsLabel',
    'Kart Kaydırma Titreşimi',
    'Card Swipe Vibration',
    'Kartenvibration',
    '振動',
    '진동',
    '震动',
    'Vibração ao Deslizar',
  ),
  _Row(
    'guideBtn',
    'Uygulama Rehberini Aç',
    'Open app guide',
    'App-Leitfaden öffnen',
    'アプリガイドを開く',
    '앱 가이드 열기',
    '打开应用指南',
    'Abrir Guia do App',
  ),
  _Row(
    'guideSubtitle',
    "Memoria'nın özelliklerini ve ipuçlarını keşfedin",
    'Discover features and navigation tips',
    'Funktionen und Gesten entdecken',
    '機能と操作方法をチェック',
    '기능 및 사용 팁 살펴보기',
    '探索功能与手势技巧',
    'Descubra recursos e dicas do Memoria',
  ),
  _Row(
    'privacyOptions',
    'Reklam gizlilik seçenekleri',
    'Ad privacy options',
    'Datenschutzeinstellungen für Werbung',
    '広告のプライバシー設定',
    '광고 개인정보 설정',
    '广告隐私选项',
    'Opções de privacidade de anúncios',
  ),
  _Row(
    'previewEnded',
    'Tema önizlemesi kapandı',
    'Theme preview ended',
    'Designvorschau beendet',
    'テーマのプレビューを終了しました',
    '테마 미리보기가 종료되었습니다',
    '主题预览已结束',
    'Prévia do tema encerrada',
  ),
  _Row(
    'offlineStorageNotice',
    '100% Çevrimdışı & Şifreli Depolama',
    '100% Offline & Encrypted Storage',
    '100% Offline & Verschlüsselter Speicher',
    '100% オフライン＆暗号化ストレージ',
    '100% 오프라인 및 암호화된 저장소',
    '100% 离线与加密存储',
    'Armazenamento 100% Offline e Criptografado',
  ),
  _Row(
    'pinActiveStatus',
    'Aktif',
    'Active',
    'Aktiv',
    '有効',
    '활성',
    '已启用',
    'Ativo',
  ),
  _Row(
    'pinInactiveStatus',
    'Korumasız',
    'Unprotected',
    'Ungeschützt',
    '未設定',
    '보호되지 않음',
    '未保护',
    'Desprotegido',
  ),
  _Row('copy', 'Kopyala', 'Copy', 'Kopieren', 'コピー', '복사', '复制', 'Copiar'),
  _Row(
    'copySuccess',
    'Kopyalandı! ✅',
    'Copied! ✅',
    'Kopiert! ✅',
    'コピーしました！ ✅',
    '복사되었습니다! ✅',
    '已复制！ ✅',
    'Copiado! ✅',
  ),
  _Row('edit', 'Düzenle', 'Edit', 'Bearbeiten', '編集', '수정', '编辑', 'Editar'),
  _Row(
    'cardColor',
    'Karta Renk Ver',
    'Set Card Color',
    'Kartenfarbe wählen',
    'カードの色設定',
    '카드 색상 설정',
    '设置卡片颜色',
    'Cor do Cartão',
  ),
  _Row(
    'deleteConfirm',
    'Bu notu silmek istediğine emin misin?',
    'Are you sure you want to delete this note?',
    'Möchten Sie diese Notiz wirklich löschen?',
    'このメモを削除してもよろしいですか？',
    '이 노트를 삭제하시겠습니까?',
    '确定要删除这条笔记吗？',
    'Tem certeza de que deseja excluir esta nota?',
  ),
  _Row(
    'undo',
    'Geri al',
    'Undo',
    'Rückgängig',
    '元に戻す',
    '실행 취소',
    '撤销',
    'Desfazer',
  ),
  _Row(
    'moreMemories',
    'Daha Fazla Anı',
    'More Memories',
    'Mehr Erinnerungen',
    'その他の思い出',
    '추억 더보기',
    '更多回忆',
    'Mais Memórias',
  ),
  _Row(
    'saveError',
    'Kaydedilemedi. Yazınız ve fotoğrafınız korundu; tekrar deneyin.',
    'Could not save. Your text and photo are still here; please retry.',
    'Speichern fehlgeschlagen. Text und Foto bleiben erhalten. Bitte erneut versuchen.',
    '保存できませんでした。文章と写真は保持されています。再試行してください。',
    '저장하지 못했습니다. 글과 사진은 유지됩니다. 다시 시도하세요.',
    '保存失败。文字和照片仍保留，请重试。',
    'Não foi possível salvar. Seu texto e foto continuam aqui; tente novamente.',
  ),
  _Row(
    'loadError',
    'Kayıtlar açılamadı. Verileriniz değiştirilmedi. Tekrar deneyin.',
    'Could not open your journal. Existing records were not changed. Please retry.',
    'Tagebuch konnte nicht geöffnet werden. Vorhandene Einträge wurden nicht geändert.',
    '日記を開けませんでした。既存の記録は変更されていません。',
    '일기를 열지 못했습니다. 기존 기록은 변경되지 않았습니다.',
    '无法打开日记，现有记录未被更改。',
    'Não foi possível abrir seu diário. Os registros existentes não foram alterados. Tente novamente.',
  ),
  _Row(
    'retry',
    'Tekrar dene',
    'Retry',
    'Erneut versuchen',
    '再試行',
    '다시 시도',
    '重试',
    'Tentar novamente',
  ),
  _Row(
    'unreadable',
    'Bazı notlar okunamadı. Okunabilen notları kullanmaya devam edebilirsiniz.',
    'Some notes could not be read. You can still use the notes that were loaded.',
    'Einige Notizen konnten nicht gelesen werden. Die geladenen Notizen sind weiterhin verfügbar.',
    '一部のメモを読み取れませんでした。読み込めたメモは引き続き使用できます。',
    '일부 메모를 읽지 못했습니다. 불러온 메모는 계속 사용할 수 있습니다.',
    '部分笔记无法读取，已加载的笔记仍可使用。',
    'Não foi possível ler algumas notas. Você ainda pode usar as notas carregadas.',
  ),
  _Row(
    'keyUnavailable',
    'Notlarınızı şifreleyen anahtar açılamadı. Notlar silinmedi. Uygulamayı yeniden başlatmayı deneyin; sorun sürerse yedeğinizden geri yükleyebilirsiniz.',
    'The key that decrypts your notes could not be opened. Your notes were not deleted. Try restarting the app; if the problem continues, restore from a backup.',
    'Der Schlüssel zum Entschlüsseln deiner Notizen konnte nicht geöffnet werden. Deine Notizen wurden nicht gelöscht. Starte die App neu; wenn das Problem bleibt, stelle eine Sicherung wieder her.',
    'メモを復号する鍵を開けませんでした。メモは削除されていません。アプリを再起動してみてください。問題が続く場合はバックアップから復元してください。',
    '메모를 복호화하는 키를 열지 못했습니다. 메모는 삭제되지 않았습니다. 앱을 다시 시작해 보세요. 문제가 계속되면 백업에서 복원하세요.',
    '无法打开解密笔记的密钥。您的笔记未被删除。请尝试重启应用；如果问题持续，请从备份恢复。',
    'Não foi possível abrir a chave que descriptografa suas notas. Suas notas não foram excluídas. Tente reiniciar o aplicativo; se o problema continuar, restaure um backup.',
  ),
  _Row(
    'recoveryExport',
    'Şifreli kurtarma kopyasını kaydet',
    'Save encrypted recovery copy',
    'Verschlüsselte Wiederherstellungskopie speichern',
    '暗号化した復旧用コピーを保存',
    '암호화 복구 사본 저장',
    '保存加密恢复副本',
    'Salvar cópia de recuperação criptografada',
  ),
  _Row(
    'recoveryHelp',
    'Bu kopya sorunlu kayıtları şifreli korur. Normal bir yedek değildir; açılması için bu cihazdaki anahtar gerekir.',
    'This copy preserves encrypted records for recovery. It is not a regular backup; it requires the key on this device.',
    'Diese Kopie bewahrt verschlüsselte Daten zur Wiederherstellung. Sie ist keine normale Sicherung und benötigt den Schlüssel auf diesem Gerät.',
    '復旧用に暗号化された記録を保存します。通常のバックアップではなく、この端末の鍵が必要です。',
    '복구를 위해 암호화된 기록을 보존합니다. 일반 백업이 아니며 이 기기의 키가 필요합니다.',
    '此副本保留加密记录用于恢复。它不是普通备份，需要此设备上的密钥。',
    'Esta cópia preserva registros criptografados para recuperação. Não é um backup comum; exige a chave neste dispositivo.',
  ),
  _Row(
    'sponsored',
    'Sponsorlu Reklam',
    'Sponsored Ad',
    'Anzeige',
    '広告',
    '광고',
    '广告',
    'Publicidade',
  ),
  _Row(
    'sponsoredContentLabel',
    'Sponsorlu içerik',
    'Sponsored content',
    'Gesponserte Inhalte',
    'スポンサーコンテンツ',
    '후원 콘텐츠',
    '赞助内容',
    'Conteúdo patrocinado',
  ),
  _Row(
    'sponsoredTitle',
    'Sponsorlu Öneriler & İpuçları',
    'Sponsored suggestions',
    'Gesponserte Empfehlungen',
    'スポンサーからのおすすめ',
    '후원 콘텐츠 추천',
    '赞助推荐',
    'Sugestões patrocinadas',
  ),
  _Row(
    'sponsoredDesc',
    'Desteğiniz için teşekkürler.',
    'Thank you for supporting Memoria.',
    'Danke, dass du Memoria unterstützt.',
    'Memoriaをご支援いただきありがとうございます。',
    'Memoria를 응원해 주셔서 감사합니다.',
    '感谢你支持 Memoria。',
    'Obrigado por apoiar o Memoria.',
  ),
  _Row(
    'reviewTitle',
    'Küçük Bir Rica ✨',
    'A Small Favor ✨',
    'Eine kleine Bitte ✨',
    '小さなお願い ✨',
    '작은 부탁 하나 ✨',
    '一个小小的请求 ✨',
    'Um Pequeno Favor ✨',
  ),
  _Row(
    'reviewDesc',
    'Anılarına eşlik etmek bizim için çok güzel. Memoria sana iyi geldiyse, Play Store\'da küçük bir değerlendirmeyle destek olmak ister misin?',
    'It\'s wonderful to accompany your memories. If Memoria brings you peace, would you consider supporting us with a brief Play Store review?',
    'Es ist schön, deine Erinnerungen zu begleiten. Wenn dir Memoria gefällt, möchtest du uns mit einer kurzen Bewertung im Play Store unterstützen?',
    'あなたの思い出に寄り添えることを嬉しく思います。もしMemoriaを気に入っていただけたら、Playストアで評価をいただけませんか？',
    '소중한 추억을 함께할 수 있어 기쁩니다. Memoria가 마음에 드셨다면, Play 스토어에서 따뜻한 별점을 남겨주시겠어요?',
    '很高兴能陪伴你的回忆旅程。如果Memoria为你带来了一份宁静，愿否在Play商店留下好评支持我们？',
    'Acompanhar suas memórias é incrível para nós. Se o Memoria tem te feito bem, gostaria de nos apoiar com uma avaliação na Play Store?',
  ),
  _Row(
    'reviewAccept',
    'Memnuniyetle',
    'With Pleasure',
    'Sehr gerne',
    '喜んで',
    '기꺼이 남기기',
    '乐意支持',
    'Com Prazer',
  ),
  _Row(
    'reviewDecline',
    'Şimdilik Değil',
    'Not Now',
    'Nicht jetzt',
    '今はしない',
    '나중에 하기',
    '暂不需要',
    'Agora Não',
  ),
  _Row(
    'onboardingDemoGrad',
    'Mezuniyet',
    'Graduation',
    'Abschluss',
    '卒業',
    '졸업',
    '毕业',
    'Formatura',
  ),
  _Row(
    'onboardingDemoCarGoal',
    'Hedefim araba almak',
    'My goal: buy a car',
    'Mein Ziel: ein Auto kaufen',
    '目標は車を買うこと',
    '내 목표는 자동차 사기',
    '我的目标是买车',
    'Minha meta é comprar um carro',
  ),
  _Row(
    'onboardingDemoJob',
    'Bugün ilk işime başladım',
    'Started my first job today',
    'Heute begann mein erster Job',
    '今日、初めての仕事を始めた',
    '오늘 첫 직장에 출근했어요',
    '今天开始了第一份工作',
    'Hoje comecei meu primeiro emprego',
  ),
  _Row(
    'onboardingDemoOffice',
    'Ofis Masam • Yeni Ekip',
    'My Desk • New Team',
    'Mein Schreibtisch • Neues Team',
    '自分のデスク • 新しい仲間',
    '내 책상 • 새로운 팀',
    '我的工位 • 新团队',
    'Minha Mesa • Nova Equipe',
  ),
  _Row(
    'onboardingDemoYesterday',
    'Dün',
    'Yesterday',
    'Gestern',
    '昨日',
    '어제',
    '昨天',
    'Ontem',
  ),
  _Row(
    'onboardingDemoTomorrow',
    'Yarın',
    'Tomorrow',
    'Morgen',
    '明日',
    '내일',
    '明天',
    'Amanhã',
  ),
  _Row('onboardingDemoGo', 'Git', 'Go', 'Los', '開く', '보기', '查看', 'Ir'),
  _Row(
    'onboardingDemoFirst',
    'İlk Anın',
    'Your First Memory',
    'Deine erste Erinnerung',
    '最初の思い出',
    '첫 번째 추억',
    '第一条回忆',
    'Sua Primeira Memória',
  ),
  _Row(
    'onboardingDemoOffline',
    'Anıların cihazında saklanır',
    'Your memories stay on your device',
    'Deine Erinnerungen bleiben auf deinem Gerät',
    '思い出は端末に保存されます',
    '추억은 기기에 저장됩니다',
    '回忆保存在你的设备上',
    'Suas memórias são salvas no seu dispositivo',
  ),
  _Row(
    'onboardingDemoQuestion',
    'Bugün ne oldu?',
    'What happened today?',
    'Was ist heute passiert?',
    '今日は何があった？',
    '오늘 무슨 일이 있었나요?',
    '今天发生了什么？',
    'O que aconteceu hoje?',
  ),
  _Row(
    'onboardingDemoHint',
    'Birkaç kelimeyle ölümsüzleştir...',
    'Capture it in a few words...',
    'Mit wenigen Worten festhalten...',
    '短い言葉で残そう...',
    '짧은 글로 남겨 보세요...',
    '用几句话记录下来...',
    'Eternize em poucas palavras...',
  ),
  _Row(
    'onboardingReturn',
    'Anılarına dön',
    'Back to your memories',
    'Zurück zu deinen Erinnerungen',
    '思い出に戻る',
    '추억으로 돌아가기',
    '返回你的回忆',
    'Voltar para suas memórias',
  ),
  _Row(
    'onboardingSkip',
    'Atla',
    'Skip',
    'Überspringen',
    'スキップ',
    '건너뛰기',
    '跳过',
    'Pular',
  ),
  _Row(
    'onboardingNext',
    'İleri',
    'Next',
    'Weiter',
    '次へ',
    '다음',
    '下一步',
    'Avançar',
  ),
  _Row('onboardingBack', 'Geri', 'Back', 'Zurück', '戻る', '이전', '上一步', 'Voltar'),
  _Row(
    'onboardingStart',
    'Hemen Başla 🚀',
    'Get Started 🚀',
    'Jetzt starten 🚀',
    '今すぐ始める 🚀',
    '지금 시작하기 🚀',
    '立即开启 🚀',
    'Começar Agora 🚀',
  ),
  _Row(
    'onboardingStep',
    '1 / 4',
    '1 of 4',
    '1 von 4',
    '1 / 4',
    '1 / 4',
    '1 / 4',
    '1 / 4',
  ),
  _Row(
    'onboardingSlide1Title',
    'Hayatının önemli anları, gün kartlarında.',
    'Life’s important moments, on day cards.',
    'Deine besonderen Momente auf Tageskarten.',
    '人生の大切な瞬間を、日ごとのカードに。',
    '삶의 소중한 순간을 하루 카드에.',
    '人生的重要时刻，珍藏在每日卡片里。',
    'Os momentos importantes da sua vida em cartões diários.',
  ),
  _Row(
    'onboardingSlide1Desc',
    'Unutmak istemediğin anları kısa notlar ve fotoğraflarla kaydet. Kartları kaydır, yıllar arasında gezin, anılarını yeniden keşfet.',
    'Save the moments you want to remember with short notes and photos. Swipe through cards, travel across years, and rediscover your memories.',
    'Halte Momente, die du nicht vergessen möchtest, mit kurzen Notizen und Fotos fest. Wische durch die Karten, reise durch die Jahre und entdecke deine Erinnerungen neu.',
    '忘れたくない瞬間を短いメモと写真で残そう。カードをスワイプして、年を越えて、思い出にもう一度出会おう。',
    '잊고 싶지 않은 순간을 짧은 메모와 사진으로 남기세요. 카드를 넘기고 여러 해를 오가며 추억을 다시 발견하세요.',
    '用简短的笔记和照片记录不想忘记的瞬间。滑动卡片，穿梭不同年份，重新发现你的回忆。',
    'Guarde os momentos que não quer esquecer com notas curtas e fotos. Deslize os cartões, viaje pelos anos e redescubra suas memórias.',
  ),
  _Row(
    'onboardingSlide1Badge1',
    'Kısa notlar yaz, fotoğraflarla tamamla.',
    'Write short notes, add photos.',
    'Schreibe kurze Notizen und füge Fotos hinzu.',
    '短いメモに写真を添えよう。',
    '짧은 메모에 사진을 더하세요.',
    '写下简短笔记，配上照片。',
    'Escreva notas curtas, complete com fotos.',
  ),
  _Row(
    'onboardingSlide1Badge2',
    'O ana ait fotoğrafı karta iliştirip ölümsüzleştir',
    'Attach meaningful photos to keep the moment alive',
    'Hängen Sie Fotos an, um den Moment unvergänglich zu machen',
    'その瞬間の写真を添えて思い出を永遠に保存',
    '그 순간의 사진을 첨부하여 소중하게 간직',
    '附上珍贵照片，定格那一刻的永恒回忆',
    'Anexe a foto daquele momento ao cartão para eternizá-lo',
  ),
  _Row(
    'onboardingSlide2Title',
    'Kartları Kaydır, Zamanda Gezin',
    'Swipe Cards, Travel Time',
    'Karten wischen, Zeit reisen',
    'カードをスワイプ、時間旅行',
    '카드를 스와이프하여 시간 여행',
    '滑动卡片，穿梭时空',
    'Deslize os Cartões, Viaje no Tempo',
  ),
  _Row(
    'onboardingSlide2Desc',
    'Tek bir parmak hareketiyle günler ve yıllar arasında zamanda yolculuk yapın.',
    'Travel smoothly between days and years with a single gesture.',
    'Reisen Sie mit einer einzigen Geste nahtlos durch Tage und Jahre.',
    '指先ひとつのジェスチャーで、日付や年代をスムーズに行き来できます。',
    '한 번의 손가락 제스처로 날짜와 연도를 자유롭게 넘나드세요.',
    '只需指尖轻轻一滑，即可在日期与年份之间自由穿梭。',
    'Viaje no tempo entre dias e anos com um único gesto.',
  ),
  _Row(
    'onboardingSlide2Badge1',
    'Sağa–sola: günler',
    'Left–right: days',
    'Links–rechts: Tage',
    '左右：日付を移動',
    '좌우: 날짜 이동',
    '左右：切换日期',
    'Esquerda–Direita: Dias',
  ),
  _Row(
    'onboardingSlide2Badge2',
    'Yukarı–aşağı: yıllar',
    'Up–down: years',
    'Hoch–runter: Jahre',
    '上下：年を移動',
    '위아래: 연도 이동',
    '上下：切换年份',
    'Cima–Baixo: Anos',
  ),
  _Row(
    'onboardingSlide3Title',
    'Hızlı Arama & Anı Sürprizi',
    'Instant Search & Memory Dice',
    'Schnellsuche & Zufallswürfel',
    'スマート検索＆思い出サイコロ',
    '스마트 검색 & 추억의 주사위',
    '智能搜索与回忆骰子',
    'Pesquisa Rápida e Surpresa de Memória',
  ),
  _Row(
    'onboardingSlide3Desc',
    'Aradığın özel anına saniyeler içinde ulaş ya da zarı atıp geçmişe ışınlan.',
    'Find any milestone in seconds or roll the dice to teleport back in time.',
    'Finden Sie jeden Meilenstein in Sekunden oder würfeln Sie für eine Zeitreise.',
    'キーワードで瞬時に目的のカードを探すか、サイコロで過去の節目へワープ。',
    '원하는 순간을 단어 하나로 즉시 찾거나, 주사위를 굴려 과거로 순간이동하세요.',
    '输入关键词秒速定位卡片，或掷出骰子随机重拾被遗忘的精彩瞬间。',
    'Encontre seu momento especial em segundos ou jogue os dados para viajar no tempo.',
  ),
  _Row(
    'onboardingSlide3Badge1',
    'Arama Butonu: Anahtar kelimeyle anında bul',
    'Search Button: Find any memory by keyword instantly',
    'Such-Button: Nach Stichworten sofort finden',
    '検索ボタン: キーワードで瞬時にカードを発見',
    '검색 버튼: 키워드로 즉시 카드 발견',
    '搜索按钮：输入关键词秒速直达',
    'Botão de Pesquisa: Encontre instantaneamente por palavra-chave',
  ),
  _Row(
    'onboardingSlide3Badge2',
    'Zar Butonu: Unutulmuş güzel anıları rastgele yeniden keşfet',
    'Dice Button: Serendipitously rediscover forgotten golden memories',
    'Würfel-Button: Vergessene schöne Momente zufällig neu entdecken',
    'サイコロ: 忘れていた大切な記憶をランダムに再発見',
    '주사위 버튼: 잊고 있던 소중한 추억을 랜덤으로 재발견',
    '骰子按钮：随机重温往昔意外的惊喜与美好',
    'Botão de Dado: Redescubra boas memórias esquecidas',
  ),
  _Row(
    'onboardingSlide4Title',
    'İlk Özel Anını Kaydet',
    'Capture Your First Milestone',
    'Halte deinen ersten Meilenstein fest',
    '最初の節目を記録しよう',
    '첫 번째 인생의 순간을 기록하세요',
    '记录你的第一个人生里程碑',
    'Guarde Sua Primeira Memória',
  ),
  _Row(
    'onboardingSlide4Desc',
    'Bugün veya yakın zamanda unutmak istemediğin ne oldu? Bir ilhama dokun veya hemen kendi cümlenle başla:',
    'What happened recently that you never want to forget? Tap an inspiration chip or write your own:',
    'Was ist kürzlich passiert, das du nie vergessen möchtest? Tippe auf eine Inspiration oder schreibe selbst:',
    '最近、忘れたくない特別な出来事はありましたか？ヒントをタップするか、自由に書いてみましょう：',
    '최근에 잊고 싶지 않은 특별한 순간이 있었나요? 추천 태그를 터치하거나 직접 작성해보세요:',
    '最近发生了什么让你难以忘怀的时刻？点击灵感标签或直接写下你的回忆：',
    'O que aconteceu hoje ou recentemente que você não quer esquecer? Toque em uma inspiração ou comece com sua própria frase:',
  ),
  _Row(
    'onboardingSlide4Badge1',
    'PIN Kodu: İsteğe bağlı ekran kilidiyle tam gizlilik',
    'Passcode / PIN: Optional lock for complete personal privacy',
    'PIN-Sperre: Optionaler Schutz für maximale Privatsphäre',
    'PINコード: 安心のパスコードロックでプライバシー保護',
    'PIN 잠금: 비밀번호로 완벽한 개인정보 보호',
    'PIN 码锁：可开启密码防护，彻底保护隐私',
    'Código PIN: Privacidade total com bloqueio de tela opcional',
  ),
  _Row(
    'onboardingSlide4Badge2',
    'Kolay Yedek: İstediğin zaman JSON veya PDF olarak indir',
    'Easy Backup: Export anytime as JSON or PDF files',
    'Einfaches Backup: Jederzeit als JSON oder PDF exportieren',
    '簡単バックアップ: いつでもJSONやPDF形式で保存可能',
    '간편 백업: 언제든 JSON 또는 PDF로 다운로드',
    '便捷备份：随时导出为 JSON 或 PDF 存档',
    'Backup Fácil: Exporte quando quiser em JSON ou PDF',
  ),
  _Row(
    'onboardingSlide4Action',
    'İlk Anını Yaz ✍️',
    'Write First Memory ✍️',
    'Erste Erinnerung schreiben ✍️',
    '最初の思い出を書く ✍️',
    '첫 번째 추억 쓰기 ✍️',
    '写下第一条回忆 ✍️',
    'Escreva Sua Primeira Memória ✍️',
  ),
  _Row(
    'onboardingInspirationTitle',
    'Hızlı İlham Başlıkları',
    'Quick Inspiration Prompts',
    'Schnell-Inspirationen',
    'クイック・インスピレーション',
    '빠른 영감 키워드',
    '灵感推荐标签',
    'Títulos de Inspiração Rápida',
  ),
  _Row(
    'onboardingPromptJobLabel',
    'İlk İşim',
    'First Job',
    'Erster Job',
    '初仕事・就職',
    '첫 출근',
    '第一份工作',
    'Primeiro Emprego',
  ),
  _Row(
    'onboardingPromptJobText',
    '💼 İlk işime başladım: ',
    '💼 Started my first job: ',
    '💼 Meinen ersten Job angetreten: ',
    '💼 初めての仕事がスタート：',
    '💼 첫 직장에 출근한 날: ',
    '💼 正式入职上班第一天：',
    '💼 Comecei meu primeiro emprego: ',
  ),
  _Row(
    'onboardingPromptGradLabel',
    'Mezuniyetim',
    'Graduation',
    'Abschluss',
    '卒業式',
    '졸업식',
    '毕业典礼',
    'Minha Formatura',
  ),
  _Row(
    'onboardingPromptGradText',
    '🎓 Mezuniyet törenim: ',
    '🎓 My graduation day: ',
    '🎓 Mein Abschluss: ',
    '🎓 卒業式の日：',
    '🎓 대학교 졸업식: ',
    '🎓 难忘的毕业典礼：',
    '🎓 Minha cerimônia de formatura: ',
  ),
  _Row(
    'onboardingPromptHomeLabel',
    'Yeni Evim',
    'New Home',
    'Neues Heim',
    '新居・引越し',
    '내 첫 집',
    '搬进新家',
    'Minha Casa Nova',
  ),
  _Row(
    'onboardingPromptHomeText',
    '🔑 Yeni evimin anahtarını aldım: ',
    '🔑 Got keys to my new home: ',
    '🔑 Schlüssel für das neue Heim erhalten: ',
    '🔑 新居の鍵を受け取りました：',
    '🔑 새 집으로 이사한 날: ',
    '🔑 拿到了新家钥匙：',
    '🔑 Recebi as chaves da minha casa nova: ',
  ),
  _Row(
    'onboardingPromptTripLabel',
    'Güzel Seyahat',
    'Great Trip',
    'Schöne Reise',
    '思い出の旅',
    '소중한 여행',
    '难忘的旅行',
    'Viagem Incrível',
  ),
  _Row(
    'onboardingPromptTripText',
    '✈️ Unutulmaz seyahatim: ',
    '✈️ Unforgettable trip: ',
    '✈️ Unvergessliche Reise: ',
    '✈️ 忘れられない旅行：',
    '✈️ 잊지 못할 특별한 여행: ',
    '✈️ 毕生难忘的一趟旅行：',
    '✈️ Minha viagem inesquecível: ',
  ),
  _Row(
    'migrationChecking',
    'Eski veri kontrol ediliyor…',
    'Checking your previous data…',
    'Vorherige Daten werden geprüft…',
    '以前のデータを確認しています…',
    '이전 데이터를 확인하고 있습니다…',
    '正在检查旧数据…',
    'Verificando seus dados anteriores…',
  ),
  _Row(
    'migrationImporting',
    'Notların aktarılıyor…',
    'Transferring your notes…',
    'Notizen werden übertragen…',
    'メモを移行しています…',
    '메모를 전송하고 있습니다…',
    '正在转移你的笔记…',
    'Transferindo suas notas…',
  ),
  _Row(
    'migrationFailed',
    'Eski notlar okunamadı. Verilerin silinmedi.',
    'Your old notes could not be read. No data was deleted.',
    'Deine alten Notizen konnten nicht gelesen werden. Es wurden keine Daten gelöscht.',
    '以前のメモを読み取れませんでした。データは削除されていません。',
    '이전 메모를 읽지 못했습니다. 데이터는 삭제되지 않았습니다.',
    '无法读取旧笔记。你的数据未被删除。',
    'Não foi possível ler suas notas antigas. Nenhum dado foi excluído.',
  ),
  _Row(
    'migrationSuccess',
    'Notların aktarıldı ✓',
    'Your notes were transferred ✓',
    'Deine Notizen wurden übertragen ✓',
    'メモを移行しました ✓',
    '메모를 전송했습니다 ✓',
    '笔记已转移 ✓',
    'Suas notas foram transferidas ✓',
  ),
  _Row(
    'migrationReadError',
    'Eski veri okunamadı: {error}',
    'Could not read previous data: {error}',
    'Vorherige Daten konnten nicht gelesen werden: {error}',
    '以前のデータを読み取れませんでした: {error}',
    '이전 데이터를 읽지 못했습니다: {error}',
    '无法读取旧数据：{error}',
    'Não foi possível ler os dados anteriores: {error}',
  ),
  _Row(
    'migrationBackupHint',
    'Eski kayıtların korunuyor. Aktarımı tekrar dene. Sorun sürerse uygulamayı kaldırmadan kurtarma desteği al.',
    'Previous records are preserved. Retry the transfer. If it still fails, get recovery support before uninstalling the app.',
    'Vorhandene Daten bleiben erhalten. Übertragung erneut versuchen. Bei weiteren Problemen vor der Deinstallation Unterstützung anfordern.',
    '以前の記録は保持されています。移行を再試行してください。失敗が続く場合、アンインストールする前に復旧のサポートを受けてください。',
    '기존 기록은 보존됩니다. 전송을 다시 시도하세요. 계속 실패하면 앱을 삭제하기 전에 복구 지원을 받으세요.',
    '原有记录已保留。请重试迁移。如果仍然失败，请在卸载应用前寻求恢复支持。',
    'Os registros anteriores estão preservados. Tente transferir novamente. Se falhar, procure suporte para recuperação antes de desinstalar o app.',
  ),
  _Row(
    'migrationContinue',
    'Uygulamaya geç ve yedeği içe aktar',
    'Continue to app and import backup',
    'Zur App wechseln und Backup importieren',
    'アプリに進んでバックアップを読み込む',
    '앱으로 이동해 백업 가져오기',
    '进入应用并导入备份',
    'Ir para o app e importar backup',
  ),
  _Row(
    'migrationHeaderSubtitle',
    'Verilerin güvende, bir an sürecek.',
    'Your data is safe — this will only take a moment.',
    'Deine Daten sind sicher — das dauert nur einen Moment.',
    'データは安全です。少しお待ちください。',
    '데이터는 안전합니다. 잠시만 기다려 주세요.',
    '你的数据安全无虞，只需片刻。',
    'Seus dados estão seguros — isso levará só um momento.',
  ),
];
