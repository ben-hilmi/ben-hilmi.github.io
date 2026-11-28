import 'app_locale.dart';
import 'locale_row.dart';

/// Vite `config/backupTranslations.js` birebir 7 dil tablosu.
class BackupStrings {
  const BackupStrings(this.language);

  final String language;

  String _v(String key) {
    final _Row? row = _byKey[key];
    if (row == null) return key;
    return row.values[AppLocale.index(language)];
  }

  /// Bakım ve testler için tüm anahtarlar.
  static List<String> get keys =>
      _rows.map((_Row row) => row.key).toList(growable: false);

  /// Anahtara göre ham çeviri (doğrulama ve bakım için).
  String value(String key) => _v(key);

  String get invalid => _v('invalid');
  String get empty => _v('empty');
  String get tooLarge => _v('tooLarge');
  String get passwordRule => _v('passwordRule');
  String get enterPassword => _v('enterPassword');
  String get merged => _v('merged');
  String get ready => _v('ready');
  String get wrongPassword => _v('wrongPassword');
  String get failed => _v('failed');
  String get encryptedTitle => _v('encryptedTitle');
  String get normalTitle => _v('normalTitle');
  String get unlockTitle => _v('unlockTitle');
  String get restore => _v('restore');
  String get heading => _v('heading');
  String get encryptedButton => _v('encryptedButton');
  String get normalButton => _v('normalButton');
  String get compatibility => _v('compatibility');
  String get lastBackup => _v('lastBackup');
  String get passwordHelp => _v('passwordHelp');
  String get unreadable => _v('unreadable');
  String get keyUnavailable => _v('keyUnavailable');
  String get partialPrompt => _v('partialPrompt');
  String get partialButton => _v('partialButton');
  String get partialSaved => _v('partialSaved');
  String get noReadable => _v('noReadable');
  String get plainWarning => _v('plainWarning');
  String get password => _v('password');
  String get confirmPassword => _v('confirmPassword');
  String get cancel => _v('cancel');
  String get working => _v('working');
  String get unlock => _v('unlock');
  String get merge => _v('merge');
  String get download => _v('download');

  /// Kalıcı sonuç kartındaki kaydedilen dosya satırı.
  String savedFile(String name, String location, String size) =>
      _v('savedFile')
          .replaceFirst('{name}', name)
          .replaceFirst('{location}', location)
          .replaceFirst('{size}', size);

  // Presentation-only labels added by the UI polish pass. Existing keys and
  // values above are intentionally left untouched.
  String get readingTitle => _v('readingTitle');
  String get invalidTitle => _v('invalidTitle');
  String get actionLabel => _v('actionLabel');
  String get normalSub => _v('normalSub');
  String get encryptedSub => _v('encryptedSub');
  String get restoreSub => _v('restoreSub');
  String get neverBackedUp => _v('neverBackedUp');
  String get showPassword => _v('showPassword');
  String get hidePassword => _v('hidePassword');

  /// Vite `reliabilityTranslations.js` — `{count}` içe aktarılan, `{dup}`
  /// zaten var olan, `{conflict}` farklı sürüm olarak korunan not sayısı.
  String restoreDetails(int count, int duplicate, int conflict) {
    final String template = conflict > 0
        ? _v('restoreDetails')
        : _v('restoreDetailsNoConflict');
    return template
        .replaceFirst('{count}', '$count')
        .replaceFirst('{dup}', '$duplicate')
        .replaceFirst('{conflict}', '$conflict');
  }

  String review(int count) => _v('review').replaceFirst('{count}', '$count');
  String photosSkipped(int count) =>
      _v('photosSkipped').replaceFirst('{count}', '$count');
  String dateHint(String date) => _v('dateHint').replaceFirst('{date}', date);
}

typedef _Row = LocaleRow;

/// Sıra: key, tr, en, de, ja, ko, zh, pt.
const List<_Row> _rows = <_Row>[
  _Row(
    'invalid',
    'Dosya geçersiz, desteklenmiyor veya 100 MiB sınırını aşıyor. Notlarınız değiştirilmedi.',
    'Invalid, unsupported or over 100 MiB backup. Your notes were not changed.',
    'Die Sicherung ist ungültig, wird nicht unterstützt oder ist größer als 100 MiB. Deine Notizen wurden nicht verändert.',
    'バックアップが無効、未対応、または100 MiBを超えています。メモは変更されていません。',
    '백업이 잘못되었거나 지원되지 않거나 100 MiB를 초과합니다. 메모는 변경되지 않았습니다.',
    '备份无效、不受支持或超过100 MiB。你的笔记未被更改。',
    'Backup inválido, incompatível ou maior que 100 MiB. Suas notas não foram alteradas.',
  ),
  _Row(
    'empty',
    'Yedekte aktarılacak not yok. Notlarınız değiştirilmedi.',
    'This backup contains no notes to import. Your notes were not changed.',
    'Diese Sicherung enthält keine Notizen zum Importieren. Deine Notizen wurden nicht verändert.',
    'このバックアップに取り込むメモがありません。メモは変更されていません。',
    '이 백업에는 가져올 메모가 없습니다. 메모는 변경되지 않았습니다.',
    '此备份没有可导入的笔记。您的笔记未被更改。',
    'Este backup não contém notas para importar. As suas notas não foram alteradas.',
  ),
  _Row(
    'tooLarge',
    'Yedek 100 MiB sınırını aşıyor.',
    'The backup exceeds the 100 MiB limit.',
    'Die Sicherung überschreitet das Limit von 100 MiB.',
    'バックアップが上限の100 MiBを超えています。',
    '백업이 100 MiB 제한을 초과했어요.',
    '备份超过 100 MiB 的大小上限。',
    'O backup excede o limite de 100 MiB.',
  ),
  _Row(
    'passwordRule',
    'En az 10 karakterli bir parola yazın; iki parola aynı olmalı.',
    'Use at least 10 characters and enter the same password twice.',
    'Verwende mindestens 10 Zeichen und gib dasselbe Passwort zweimal ein.',
    '10文字以上のパスワードを同じ内容で2回入力してください。',
    '10자 이상의 비밀번호를 두 번 동일하게 입력하세요.',
    '请使用至少10个字符的密码，并输入两次相同的密码。',
    'Use pelo menos 10 caracteres e digite a mesma senha duas vezes.',
  ),
  _Row(
    'enterPassword',
    'Yedek parolasını yazın.',
    'Enter the backup password.',
    'Gib das Passwort der Sicherung ein.',
    'バックアップのパスワードを入力してください。',
    '백업 비밀번호를 입력하세요.',
    '请输入备份密码。',
    'Digite a senha do backup.',
  ),
  _Row(
    'merged',
    'Yedek mevcut notlarla birleştirildi.',
    'Backup merged with existing notes.',
    'Die Sicherung wurde mit den vorhandenen Notizen zusammengeführt.',
    'バックアップを既存のメモと統合しました。',
    '백업을 기존 메모와 병합했습니다.',
    '备份已与现有笔记合并。',
    'O backup foi mesclado com as notas existentes.',
  ),
  _Row(
    'ready',
    'Yedek dosyası hazır; indirmelerinizi kontrol edin.',
    'Backup ready; check your downloads.',
    'Die Sicherung ist bereit. Prüfe deine Downloads.',
    'バックアップの準備ができました。ダウンロードを確認してください。',
    '백업이 준비되었습니다. 다운로드를 확인하세요.',
    '备份已准备好，请检查下载文件。',
    'Backup pronto. Confira seus downloads.',
  ),
  _Row(
    'wrongPassword',
    'Parola yanlış veya dosya zarar görmüş. Notlarınız değiştirilmedi.',
    'Wrong password or damaged file. Your notes were not changed.',
    'Falsches Passwort oder beschädigte Datei. Deine Notizen wurden nicht verändert.',
    'パスワードが違うか、ファイルが破損しています。メモは変更されていません。',
    '비밀번호가 틀리거나 파일이 손상되었습니다. 메모는 변경되지 않았습니다.',
    '密码错误或文件已损坏。你的笔记未被更改。',
    'Senha incorreta ou arquivo danificado. Suas notas não foram alteradas.',
  ),
  _Row(
    'failed',
    'İşlem tamamlanamadı. Mevcut notlarınızı silmeyin; yeniden deneyebilirsiniz.',
    'Could not complete the operation. Keep your existing notes and try again.',
    'Der Vorgang konnte nicht abgeschlossen werden. Behalte deine vorhandenen Notizen und versuche es erneut.',
    '処理を完了できませんでした。既存のメモを削除せず、もう一度お試しください。',
    '작업을 완료하지 못했습니다. 기존 메모를 삭제하지 말고 다시 시도하세요.',
    '无法完成操作。请保留现有笔记并重试。',
    'Não foi possível concluir a operação. Mantenha suas notas existentes e tente novamente.',
  ),
  _Row(
    'encryptedTitle',
    'Parolalı yedek al',
    'Create password-protected backup',
    'Passwortgeschützte Sicherung erstellen',
    'パスワード付きバックアップを作成',
    '비밀번호로 보호된 백업 만들기',
    '创建加密备份',
    'Criar backup com senha',
  ),
  _Row(
    'normalTitle',
    'Normal yedek al',
    'Create normal backup',
    'Unverschlüsselte Sicherung erstellen',
    '暗号化なしのバックアップを作成',
    '암호화되지 않은 백업 만들기',
    '创建未加密备份',
    'Criar backup sem criptografia',
  ),
  _Row(
    'unlockTitle',
    'Yedek parolasını gir',
    'Enter backup password',
    'Passwort der Sicherung eingeben',
    'バックアップのパスワードを入力',
    '백업 비밀번호 입력',
    '输入备份密码',
    'Digite a senha do backup',
  ),
  _Row(
    'restore',
    'Yedekten geri yükle',
    'Restore from backup',
    'Sicherung wiederherstellen',
    'バックアップから復元',
    '백업에서 복원',
    '从备份恢复',
    'Restaurar backup',
  ),
  _Row(
    'heading',
    'Notları Yedekle ve Geri Yükle',
    'Backup and restore',
    'Sichern und wiederherstellen',
    'バックアップと復元',
    '백업 및 복원',
    '备份与恢复',
    'Backup e restauração',
  ),
  _Row(
    'encryptedButton',
    'Parolalı yedek al',
    'Password-protected backup',
    'Passwortgeschützte Sicherung',
    'パスワード付きバックアップ',
    '비밀번호로 보호된 백업',
    '加密备份',
    'Backup com senha',
  ),
  _Row(
    'normalButton',
    'Normal yedek al',
    'Normal backup',
    'Unverschlüsselte Sicherung',
    '暗号化なしのバックアップ',
    '암호화되지 않은 백업',
    '未加密备份',
    'Backup sem criptografia',
  ),
  _Row(
    'compatibility',
    'Eski JSON ve parolalı yedekler aynı yerden yüklenir. Mevcut notlar silinmez.',
    'Restore old JSON and protected backups here. Existing notes are kept.',
    'Alte JSON-Dateien und geschützte Sicherungen hier wiederherstellen. Vorhandene Notizen bleiben erhalten.',
    '古いJSONとパスワード付きバックアップをここから復元できます。既存のメモは保持されます。',
    '이전 JSON 및 비밀번호로 보호된 백업을 여기에서 복원하세요. 기존 메모는 유지됩니다.',
    '在此恢复旧版JSON和加密备份。现有笔记将被保留。',
    'Restaure aqui backups JSON antigos e backups protegidos. As notas existentes serão mantidas.',
  ),
  _Row(
    'lastBackup',
    'Son yedek: ',
    'Last backup: ',
    'Letzte Sicherung: ',
    '前回のバックアップ：',
    '마지막 백업: ',
    '上次备份：',
    'Último backup: ',
  ),
  _Row(
    'passwordHelp',
    'Uygulama PIN’inden ayrı, en az 10 karakterli bir parola belirleyin. Başka cihazda da bu parola gerekir. Unutursanız bu yedek açılamaz.',
    'Choose a separate password of at least 10 characters. You will need it on another device. A forgotten password cannot be recovered.',
    'Wähle ein von der App-PIN unabhängiges Passwort mit mindestens 10 Zeichen. Du brauchst es auch auf einem anderen Gerät. Ohne dieses Passwort lässt sich die Sicherung nicht öffnen.',
    'アプリのPINとは別に、10文字以上のパスワードを設定してください。他の端末でも必要です。忘れると、このバックアップは開けません。',
    '앱 PIN과 다른 10자 이상의 비밀번호를 설정하세요. 다른 기기에서도 필요합니다. 잊어버리면 이 백업을 열 수 없습니다.',
    '请设置一个与应用PIN不同且至少包含10个字符的密码。在其他设备上也需要此密码。忘记密码后将无法打开此备份。',
    'Escolha uma senha diferente do PIN do aplicativo, com pelo menos 10 caracteres. Ela também será necessária em outro dispositivo. Sem essa senha, o backup não poderá ser aberto.',
  ),
  _Row(
    'unreadable',
    'Bazı notlar okunamadı. Okunabilen notları kullanmaya devam edebilirsiniz.',
    'Some notes could not be read. You can still use the notes that were loaded.',
    'Einige Notizen konnten nicht gelesen werden. Die geladenen Notizen sind weiterhin verfügbar.',
    '一部のメモを読み込めませんでした。読み込めたメモは引き続き使えます。',
    '일부 메모를 읽을 수 없습니다. 불러온 메모는 계속 사용할 수 있습니다.',
    '部分笔记无法读取。您仍可使用已加载的笔记。',
    'Não foi possível ler algumas notas. Você ainda pode usar as notas carregadas.',
  ),
  _Row(
    'keyUnavailable',
    'Notlarınızı şifreleyen anahtar açılamadı. Notlar silinmedi. Uygulamayı yeniden başlatmayı deneyin; sorun sürerse yedeğinizden geri yükleyebilirsiniz.',
    'The key that decrypts your notes could not be opened. Your notes were not deleted. Try restarting the app; if the problem continues, restore from a backup.',
    'Der Schlüssel zum Entschlüsseln deiner Notizen konnte nicht geöffnet werden. Deine Notizen wurden nicht gelöscht. Starte die App neu; wenn das Problem bleibt, stelle eine Sicherung wieder her.',
    'メモを復号する鍵を開けませんでした。メモは削除されていません。アプリを再起動してください。解決しない場合はバックアップから復元できます。',
    '메모를 복호화하는 키를 열 수 없습니다. 메모는 삭제되지 않았습니다. 앱을 다시 시작해 보세요. 문제가 계속되면 백업에서 복원할 수 있습니다.',
    '无法打开用于解密笔记的密钥。您的笔记未被删除。请尝试重启应用；如果问题仍然存在，可以从备份恢复。',
    'Não foi possível abrir a chave que descriptografa suas notas. Suas notas não foram excluídas. Tente reiniciar o aplicativo; se o problema continuar, restaure um backup.',
  ),
  _Row(
    'partialPrompt',
    'Bazı notlar okunamadı. İsterseniz yalnızca okunabilen notları yedekleyebilirsiniz.',
    'Some notes could not be read. You can save a backup of the readable notes.',
    'Einige Notizen konnten nicht gelesen werden. Du kannst die lesbaren Notizen sichern.',
    '一部のメモを読み込めませんでした。読み込めたメモだけをバックアップできます。',
    '일부 메모를 읽을 수 없습니다. 읽을 수 있는 메모만 백업할 수 있습니다.',
    '部分笔记无法读取。您可以仅备份可读取的笔记。',
    'Não foi possível ler algumas notas. Você pode salvar uma cópia das notas legíveis.',
  ),
  _Row(
    'partialButton',
    'Okunabilenleri yedekle',
    'Back up readable notes',
    'Lesbare Notizen sichern',
    '読み込めたメモを保存',
    '읽을 수 있는 메모 백업',
    '备份可读取的笔记',
    'Salvar notas legíveis',
  ),
  _Row(
    'partialSaved',
    'Kısmi yedek kaydedildi. Okunamayan notlar dosyaya eklenmedi.',
    'Partial backup saved. Unreadable notes were omitted.',
    'Teilsicherung gespeichert. Nicht lesbare Notizen fehlen in der Datei.',
    '部分バックアップを保存しました。読み込めなかったメモは含まれていません。',
    '부분 백업을 저장했습니다. 읽을 수 없는 메모는 제외했습니다.',
    '已保存部分备份。文件中未包含无法读取的笔记。',
    'Backup parcial salvo. As notas ilegíveis não foram incluídas.',
  ),
  _Row(
    'noReadable',
    'Yedeklenebilecek okunabilir not bulunamadı.',
    'No readable notes are available to back up.',
    'Es sind keine lesbaren Notizen zum Sichern verfügbar.',
    'バックアップできるメモがありません。',
    '백업할 수 있는 메모가 없습니다.',
    '没有可备份的笔记。',
    'Nenhuma nota legível está disponível para backup.',
  ),
  _Row(
    'plainWarning',
    'Bu dosya notlarınızı ve fotoğraflarınızı şifresiz içerir. Dosyaya erişen kişiler içeriği okuyabilir.',
    'This file contains your notes and photos without encryption. Anyone with the file can read them.',
    'Diese Datei enthält deine Notizen und Fotos unverschlüsselt. Wer Zugriff auf die Datei hat, kann sie lesen.',
    'このファイルにはメモと写真が暗号化されずに保存されます。ファイルにアクセスできる人は内容を読めます。',
    '이 파일에는 메모와 사진이 암호화되지 않은 상태로 저장됩니다. 파일에 접근할 수 있는 사람은 내용을 읽을 수 있습니다.',
    '此文件包含未加密的笔记和照片。任何能够访问此文件的人都可以读取其内容。',
    'Este arquivo contém suas notas e fotos sem criptografia. Qualquer pessoa com acesso ao arquivo poderá ler seu conteúdo.',
  ),
  _Row(
    'password',
    'Yedek parolası',
    'Backup password',
    'Passwort der Sicherung',
    'バックアップのパスワード',
    '백업 비밀번호',
    '备份密码',
    'Senha do backup',
  ),
  _Row(
    'confirmPassword',
    'Parolayı tekrar yaz',
    'Confirm password',
    'Passwort bestätigen',
    'パスワードを再入力',
    '비밀번호 확인',
    '确认密码',
    'Confirme a senha',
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
    'working',
    'İşleniyor…',
    'Working…',
    'Wird verarbeitet…',
    '処理中…',
    '처리 중…',
    '处理中…',
    'Processando…',
  ),
  _Row(
    'unlock',
    'Yedeği aç',
    'Unlock',
    'Entsperren',
    'ロック解除',
    '잠금 해제',
    '解锁',
    'Desbloquear',
  ),
  _Row(
    'merge',
    'Birleştir ve yükle',
    'Merge and restore',
    'Zusammenführen und wiederherstellen',
    '統合して復元',
    '병합 및 복원',
    '合并并恢复',
    'Mesclar e restaurar',
  ),
  _Row(
    'download',
    'Yedeği indir',
    'Download backup',
    'Sicherung herunterladen',
    'バックアップをダウンロード',
    '백업 다운로드',
    '下载备份',
    'Baixar backup',
  ),
  _Row(
    'restoreDetails',
    '{count} anı aktarıldı, {dup} anı zaten mevcut. {conflict} farklı sürüm ayrıca korundu.',
    '{count} memories imported, {dup} already present. {conflict} different versions also preserved.',
    '{count} importiert, {dup} bereits vorhanden. {conflict} abweichende Versionen zusätzlich erhalten.',
    '{count}件を取り込み、{dup}件は既存です。異なる{conflict}件の版も保持しました。',
    '{count}개 가져옴, {dup}개는 이미 존재합니다. 다른 버전 {conflict}개도 보존했습니다.',
    '已导入{count}条，{dup}条已存在。另外保留了{conflict}个不同版本。',
    '{count} memórias importadas, {dup} já existentes. {conflict} versões diferentes também foram preservadas.',
  ),
  _Row(
    'restoreDetailsNoConflict',
    '{count} anı aktarıldı, {dup} anı zaten mevcut.',
    '{count} memories imported, {dup} already present.',
    '{count} importiert, {dup} bereits vorhanden.',
    '{count}件を取り込み、{dup}件は既存です。',
    '{count}개 가져옴, {dup}개는 이미 존재합니다.',
    '已导入{count}条，{dup}条已存在。',
    '{count} memórias importadas, {dup} já existentes.',
  ),
  _Row(
    'review',
    'Dosyada {count} not var. Mevcut notlarla birleştirilecek; aynı notlar tekrarlanmayacak, çakışan farklı içerikler korunacak.',
    'The file contains {count} notes. Existing notes will be kept, duplicates skipped and conflicting content preserved.',
    'Die Datei enthält {count} Notizen. Vorhandene Notizen bleiben erhalten, Duplikate werden übersprungen und abweichende Inhalte bleiben erhalten.',
    'ファイルには{count}件のメモがあります。既存のメモは保持され、重複は省かれ、内容が異なるメモも保持されます。',
    '파일에 메모 {count}개가 있습니다. 기존 메모는 유지되고 중복은 건너뛰며 내용이 다른 메모도 보존됩니다.',
    '文件包含{count}条笔记。现有笔记将保留，重复内容将跳过，有差异的内容也将保留。',
    'O arquivo contém {count} notas. As notas existentes serão mantidas, duplicatas serão ignoradas e conteúdos conflitantes serão preservados.',
  ),
  _Row(
    'photosSkipped',
    '{count} fotoğraf bu dosyaya gömülü olmadığı için atlandı. Notlarınız korunacak.',
    '{count} photo(s) were not embedded in this file and will be skipped. Your notes are kept.',
    '{count} Foto(s) waren nicht in dieser Datei eingebettet und werden übersprungen. Ihre Notizen bleiben erhalten.',
    'このファイルに埋め込まれていない写真が{count}件あるため、スキップします。メモは保持されます。',
    '이 파일에 포함되지 않은 사진 {count}장은 건너뜁니다. 메모는 유지됩니다.',
    '此文件中有{count}张照片未内嵌，将被跳过。您的笔记会保留。',
    '{count} foto(s) não estavam incorporadas neste ficheiro e serão ignoradas. As suas notas são mantidas.',
  ),
  _Row(
    'dateHint',
    '{date} tarihine yazıyorsun',
    'Writing for {date}',
    'Du schreibst für den {date}',
    '{date}のメモを入力しています',
    '{date}의 메모를 작성 중입니다',
    '正在为{date}写笔记',
    'Você está escrevendo para {date}',
  ),
  _Row(
    'readingTitle',
    'Yedek okunuyor…',
    'Reading backup…',
    'Sicherung wird gelesen…',
    'バックアップを読み込み中…',
    '백업을 읽는 중…',
    '正在读取备份…',
    'Lendo backup…',
  ),
  _Row(
    'invalidTitle',
    'Yedek açılamadı',
    'Could not open backup',
    'Sicherung konnte nicht geöffnet werden',
    'バックアップを開けませんでした',
    '백업을 열 수 없습니다',
    '无法打开备份',
    'Não foi possível abrir o backup',
  ),
  _Row(
    'actionLabel',
    'Yedekle',
    'Back up',
    'Sichern',
    'バックアップ',
    '백업',
    '备份',
    'Fazer backup',
  ),
  _Row('normalSub', 'Normal', 'Normal', 'Normal', '通常', '일반', '普通', 'Normal'),
  _Row(
    'encryptedSub',
    'Şifreli',
    'Protected',
    'Geschützt',
    'パスワード',
    '보호됨',
    '加密',
    'Protegido',
  ),
  _Row(
    'restoreSub',
    'Yedekten',
    'Restore',
    'Wiederherstellen',
    '復元',
    '복원',
    '恢复',
    'Restaurar',
  ),
  _Row(
    'neverBackedUp',
    'Henüz yedek alınmadı',
    'Never backed up',
    'Noch keine Sicherung erstellt',
    'まだバックアップがありません',
    '아직 백업이 없습니다',
    '尚未备份',
    'Nunca foi feito backup',
  ),
  _Row(
    'showPassword',
    'Parolayı göster',
    'Show password',
    'Passwort anzeigen',
    'パスワードを表示',
    '비밀번호 표시',
    '显示密码',
    'Mostrar senha',
  ),
  _Row(
    'hidePassword',
    'Parolayı gizle',
    'Hide password',
    'Passwort verbergen',
    'パスワードを隠す',
    '비밀번호 숨기기',
    '隐藏密码',
    'Ocultar senha',
  ),
  _Row(
    'savedFile',
    'Dosya: {name} · {location} · {size}',
    'File: {name} · {location} · {size}',
    'Datei: {name} · {location} · {size}',
    'ファイル: {name} · {location} · {size}',
    '파일: {name} · {location} · {size}',
    '文件: {name} · {location} · {size}',
    'Ficheiro: {name} · {location} · {size}',
  ),
];

final Map<String, _Row> _byKey = <String, _Row>{
  for (final _Row row in _rows) row.key: row,
};
