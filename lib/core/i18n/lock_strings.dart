import 'app_locale.dart';
import 'locale_row.dart';

/// Vite `config/lockTranslations.js` birebir 7 dil tablosu.
class LockStrings {
  const LockStrings(this.language);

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

  /// Vite `AppLockSettings.jsx:26` — `dict.pinDisabledHint` hiçbir dilde
  /// tanımlı olmadığı için tüm dillerde aynı fallback metni kullanılır.
  String get pinDisabledHint => _v('pinDisabledHint');

  String get appLock => _v('appLock');
  String get lockOff => _v('lockOff');
  String get lockDevice => _v('lockDevice');
  String get lockDeviceHint => _v('lockDeviceHint');
  String get lockPin => _v('lockPin');
  String get lockPinHint => _v('lockPinHint');
  String get lockBrowser => _v('lockBrowser');
  String get lockNotSet => _v('lockNotSet');
  String get lockFailed => _v('lockFailed');
  String get lockCancelled => _v('lockCancelled');
  String get lockUnlock => _v('lockUnlock');
  String get lockMessage => _v('lockMessage');
  String get lockChanged => _v('lockChanged');
  String get lockChecking => _v('lockChecking');
}

typedef _Row = LocaleRow;

const List<_Row> _rows = <_Row>[
  _Row(
    'pinDisabledHint',
    'Ek gizlilik için PIN ekleyin',
    'Ek gizlilik için PIN ekleyin',
    'Ek gizlilik için PIN ekleyin',
    'Ek gizlilik için PIN ekleyin',
    'Ek gizlilik için PIN ekleyin',
    'Ek gizlilik için PIN ekleyin',
    'Ek gizlilik için PIN ekleyin',
  ),
  _Row(
    'appLock',
    'Uygulama kilidi',
    'App lock',
    'App-Sperre',
    'アプリロック',
    '앱 잠금',
    '应用锁',
    'Bloqueio do aplicativo',
  ),
  _Row('lockOff', 'Kapalı', 'Off', 'Aus', 'オフ', '끄기', '关闭', 'Desativado'),
  _Row(
    'lockDevice',
    'Telefon kilidiyle aç',
    'Use phone lock',
    'Gerätesperre verwenden',
    '端末のロックを使う',
    '휴대전화 잠금 사용',
    '使用手机锁',
    'Usar bloqueio do celular',
  ),
  _Row(
    'lockDeviceHint',
    'Parmak izi veya telefonunun deseni, PIN’i ya da şifresi.',
    'Fingerprint or your phone’s pattern, PIN or password.',
    'Fingerabdruck oder Muster, PIN bzw. Passwort deines Telefons.',
    '指紋、または端末のパターン・PIN・パスワード。',
    '지문 또는 휴대전화의 패턴, PIN, 비밀번호.',
    '指纹或手机的图案、PIN码、密码。',
    'Impressão digital, padrão, PIN ou senha do telefone.',
  ),
  _Row(
    'lockPin',
    'Memoria PIN’iyle aç',
    'Use Memoria PIN',
    'Memoria-PIN verwenden',
    'MemoriaのPINを使う',
    'Memoria PIN 사용',
    '使用Memoria PIN码',
    'Usar PIN do Memoria',
  ),
  _Row(
    'lockPinHint',
    'Günlüğün için ayrı bir PIN belirle.',
    'Set a separate PIN for your journal.',
    'Eine eigene PIN für dein Tagebuch festlegen.',
    '日記専用のPINを設定します。',
    '일기 전용 PIN을 설정하세요.',
    '为日记设置单独的PIN码。',
    'Defina um PIN separado para o seu diário.',
  ),
  _Row(
    'lockBrowser',
    'Telefon kilidi Android uygulamasında kullanılabilir.',
    'Phone lock is available in the Android app.',
    'Die Gerätesperre ist in der Android-App verfügbar.',
    '端末ロックはAndroidアプリで利用できます。',
    '휴대전화 잠금은 Android 앱에서 사용할 수 있습니다.',
    '手机锁功能可在Android应用中使用。',
    'O bloqueio por celular está disponível no aplicativo Android.',
  ),
  _Row(
    'lockNotSet',
    'Önce telefonunun ayarlarından bir ekran kilidi belirle.',
    'Set a screen lock in your phone’s settings first.',
    'Richte zuerst eine Displaysperre in den Geräteeinstellungen ein.',
    '先に端末の設定で画面ロックを設定してください。',
    '먼저 휴대전화 설정에서 화면 잠금을 설정하세요.',
    '请先在手机设置中设置屏幕锁。',
    'Configure primeiro um bloqueio de tela nas configurações do celular.',
  ),
  _Row(
    'lockFailed',
    'Doğrulama açılamadı. Tekrar dene.',
    'Could not open authentication. Try again.',
    'Authentifizierung nicht verfügbar. Versuche es erneut.',
    '認証を開けませんでした。もう一度お試しください。',
    '인증을 열 수 없습니다. 다시 시도하세요.',
    '无法打开身份验证，请重试。',
    'Não foi possível abrir a autenticação. Tente novamente.',
  ),
  _Row(
    'lockCancelled',
    'Doğrulama iptal edildi. Kilit ayarı değiştirilmedi.',
    'Authentication cancelled. Lock settings were not changed.',
    'Authentifizierung abgebrochen. Sperre unverändert.',
    '認証をキャンセルしました。ロック設定は変更されていません。',
    '인증이 취소되었습니다. 잠금 설정은 변경되지 않았습니다.',
    '已取消验证，锁定设置未更改。',
    'Autenticação cancelada. As configurações de bloqueio não foram alteradas.',
  ),
  _Row(
    'lockUnlock',
    'Kilidi aç',
    'Unlock',
    'Entsperren',
    'ロック解除',
    '잠금 해제',
    '解锁',
    'Desbloquear',
  ),
  _Row(
    'lockMessage',
    'Anılarını görmek için telefon kilidinle doğrula.',
    'Authenticate with your phone lock to view your memories.',
    'Entsperre mit deinem Telefon, um Erinnerungen anzusehen.',
    '思い出を見るには端末ロックで認証してください。',
    '추억을 보려면 휴대전화 잠금으로 인증하세요.',
    '请使用手机锁验证身份以查看回忆。',
    'Autentique com o bloqueio do celular para ver suas memórias.',
  ),
  _Row(
    'lockChanged',
    'Kilit yöntemi güncellendi.',
    'Lock method updated.',
    'Sperrmethode aktualisiert.',
    'ロック方法を更新しました。',
    '잠금 방식이 변경되었습니다.',
    '锁定方式已更新。',
    'Método de bloqueio atualizado.',
  ),
  _Row(
    'lockChecking',
    'Doğrulanıyor…',
    'Authenticating…',
    'Wird überprüft…',
    '認証中…',
    '인증 중…',
    '验证中…',
    'Verificando…',
  ),
];

final Map<String, _Row> _byKey = <String, _Row>{
  for (final _Row row in _rows) row.key: row,
};
