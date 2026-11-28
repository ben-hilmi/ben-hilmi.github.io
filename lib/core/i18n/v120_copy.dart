import 'app_locale.dart';

// Published v120 copy; language order is independent of AppStrings rows,
// but locale normalization is shared with every other catalog.
class V120Copy {
  const V120Copy(this.language);
  final String language;

  String get _code => AppLocale.canonical(language);

  String _get(String key) =>
      (_copy[_code] ?? _copy[AppLocale.fallback]!)[key] ??
      _copy[AppLocale.fallback]![key]!;

  /// Bakım ve testler için tüm anahtarlar (TR tablosundan türetilir).
  static List<String> get keys =>
      _copy[AppLocale.fallback]!.keys.toList(growable: false);

  /// Anahtara göre ham metin; eksik anahtar TR'ye düşer.
  String value(String key) => _get(key);
  String get reminderTitle => _get('reminderTitle');
  String get reminderBody => _get('reminderBody');
  String get onThisDayTitle => _get('onThisDayTitle');
  String get onThisDayLockedBody => _get('onThisDayLockedBody');
  String get onThisDayPhotoBody => _get('onThisDayPhotoBody');
  String get editNoteHeader => _get('editNoteHeader');
  String get inputCancel => _get('inputCancel');
  String get noteAppearance => _get('noteAppearance');
  String get framed => _get('framed');
  String get plain => _get('plain');
  String get appearanceHelp => _get('appearanceHelp');
  String get livePreview => _get('livePreview');

  /// Bildirim izni açıklaması ve "Ayarlarda aç" bağlantısı (A5).
  String get notificationRationale => _get('notificationRationale');
  String get notificationAllow => _get('notificationAllow');
  String get openNotificationSettings => _get('openNotificationSettings');
}

const Map<String, Map<String, String>> _copy = <String, Map<String, String>>{
  'tr': <String, String>{
    'reminderTitle': "Memoria",
    'reminderBody': "Bugünün önemli ve unutmak istemediğin notunu yaz",
    'onThisDayTitle': "Geçen Yıl Bugün",
    'onThisDayLockedBody': "Özel bir anın var. Görmek için dokun",
    'onThisDayPhotoBody': "Bir fotoğraf bırakmıştın",
    'editNoteHeader': "Notu Düzenle",
    'inputCancel': "İptal",
    'noteAppearance': "Not görünümü",
    'framed': "Çerçeveli",
    'plain': "Sade",
    'appearanceHelp':
        "Sade görünümde anılar ince bir zaman çizgisinde sıralanır.",
    'livePreview': "Canlı önizleme",
    'notificationRationale': "Hatırlatıcılar için bildirim izni gerekiyor. Notlarını zamanında gösterebilmemiz için izin ver.",
    'notificationAllow': "İzin ver",
    'openNotificationSettings': "Ayarlarda aç",
  },
  'en': <String, String>{
    'reminderTitle': "Memoria",
    'reminderBody': "How was your day? Capture your moments in a few words.",
    'onThisDayTitle': "This Day Last Year",
    'onThisDayLockedBody': "You have a private memory. Tap to view",
    'onThisDayPhotoBody': "You captured a photo",
    'editNoteHeader': "Edit Note",
    'inputCancel': "Cancel",
    'noteAppearance': "Note appearance",
    'framed': "Framed",
    'plain': "Simple",
    'appearanceHelp': "Simple notes follow a subtle timeline.",
    'livePreview': "Live preview",
    'notificationRationale': "Reminders need notification permission so your notes can appear on time.",
    'notificationAllow': "Allow",
    'openNotificationSettings': "Open settings",
  },
  'de': <String, String>{
    'reminderTitle': "Memoria",
    'reminderBody': "Wie war dein Tag? Halte deine Momente fest.",
    'onThisDayTitle': "Heute vor einem Jahr",
    'onThisDayLockedBody': "Du hast eine private Erinnerung. Tippe zum Ansehen",
    'onThisDayPhotoBody': "Du hast ein Foto festgehalten",
    'editNoteHeader': "Notiz bearbeiten",
    'inputCancel': "Abbrechen",
    'noteAppearance': "Notizansicht",
    'framed': "Mit Rahmen",
    'plain': "Schlicht",
    'appearanceHelp': "Schlichte Notizen folgen einer dezenten Zeitleiste.",
    'livePreview': "Live-Vorschau",
    'notificationRationale': "Erinnerungen benötigen die Benachrichtigungsberechtigung, damit Notizen rechtzeitig erscheinen.",
    'notificationAllow': "Erlauben",
    'openNotificationSettings': "Einstellungen öffnen",
  },
  'ja': <String, String>{
    'reminderTitle': "Memoria",
    'reminderBody': "今日はどんな一日でしたか？思い出を少し残してみましょう。",
    'onThisDayTitle': "去年の今日",
    'onThisDayLockedBody': "大切な思い出があります。タップして表示",
    'onThisDayPhotoBody': "写真を残していました",
    'editNoteHeader': "メモを編集",
    'inputCancel': "キャンセル",
    'noteAppearance': "ノートの表示",
    'framed': "枠あり",
    'plain': "シンプル",
    'appearanceHelp': "シンプル表示では控えめなタイムラインにノートを並べます。",
    'livePreview': "ライブプレビュー",
    'notificationRationale': "リマインダーには通知権限が必要です。ノートを時間どおりに表示します。",
    'notificationAllow': "許可",
    'openNotificationSettings': "設定を開く",
  },
  'ko': <String, String>{
    'reminderTitle': "Memoria",
    'reminderBody': "오늘 어떤 하루를 보내셨나요? 소중한 순간을 기록해보세요.",
    'onThisDayTitle': "작년 오늘",
    'onThisDayLockedBody': "소중한 기억이 있습니다. 탭하여 확인",
    'onThisDayPhotoBody': "사진을 남겼습니다",
    'editNoteHeader': "노트 수정",
    'inputCancel': "취소",
    'noteAppearance': "노트 모양",
    'framed': "테두리",
    'plain': "심플",
    'appearanceHelp': "심플 보기에서는 은은한 타임라인에 노트를 표시합니다.",
    'livePreview': "실시간 미리보기",
    'notificationRationale': "알림을 허용하면 노트를 제때 보여드릴 수 있습니다.",
    'notificationAllow': "허용",
    'openNotificationSettings': "설정 열기",
  },
  'zh': <String, String>{
    'reminderTitle': "Memoria",
    'reminderBody': "今天过得怎么样？用几句话记录下美好的瞬间吧。",
    'onThisDayTitle': "去年今日",
    'onThisDayLockedBody': "你有一段私密回忆。点击查看",
    'onThisDayPhotoBody': "你留下了一张照片",
    'editNoteHeader': "编辑笔记",
    'inputCancel': "取消",
    'noteAppearance': "笔记外观",
    'framed': "边框",
    'plain': "简洁",
    'appearanceHelp': "简洁模式使用简约时间线排列笔记。",
    'livePreview': "实时预览",
    'notificationRationale': "提醒需要通知权限，才能按时显示你的笔记。",
    'notificationAllow': "允许",
    'openNotificationSettings': "打开设置",
  },
  'pt': <String, String>{
    'reminderTitle': "Memoria",
    'reminderBody': "Escreva uma nota importante do seu dia para não esquecer",
    'onThisDayTitle': "Neste Dia no Ano Passado",
    'onThisDayLockedBody': "Você tem uma memória especial. Toque para ver",
    'onThisDayPhotoBody': "Você deixou uma foto",
    'editNoteHeader': "Editar Nota",
    'inputCancel': "Cancelar",
    'noteAppearance': "Aparência das notas",
    'framed': "Com borda",
    'plain': "Simples",
    'appearanceHelp': "Notas simples seguem uma linha do tempo discreta.",
    'livePreview': "Prévia ao vivo",
    'notificationRationale': "Os lembretes precisam da permissão de notificações para mostrar suas notas na hora.",
    'notificationAllow': "Permitir",
    'openNotificationSettings': "Abrir configurações",
  },
};
