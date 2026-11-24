// Kamu API'sindeki callback adları ile özel alan adları farklıdır; enjeksiyon
// noktaları okunabilir kalsın diye initializing formal yerine eşleme kullanılır.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import '../../../data/models/journal_entry.dart';
import '../../../domain/services/journal_reminders.dart';

/// `HomeDeck` hatırlatıcı yaşam döngüsünü widget'tan bağımsız yönetir.
///
/// Tüm widget erişimi enjeksiyoncallback'leriyle gelir; sabit 1dk periyot,
/// gizlilik değişimi ve bekleyen navigasyon tüketimi aynı sırada korunur.
class HomeDeckRemindersController {
  HomeDeckRemindersController({
    required Stream<ReminderNavigation> opened,
    required Future<void> Function(
      JournalEntries entries,
      String language,
      bool redact,
    )
    configure,
    required ReminderNavigation? Function() takePending,
    required Future<bool> Function() requestPermissionAfterSave,
    required Future<void> Function(bool redact) setPrivacy,
    required JournalEntries Function() entries,
    required String Function() language,
    required bool Function() isRedacted,
    required bool Function() isActive,
    required bool Function() isJournalReady,
    required bool Function() canConsume,
    required void Function(ReminderNavigation event) onNavigate,
  }) : _opened = opened,
       _configure = configure,
       _takePending = takePending,
       _requestPermissionAfterSave = requestPermissionAfterSave,
       _setPrivacy = setPrivacy,
       _entries = entries,
       _language = language,
       _isRedacted = isRedacted,
       _isActive = isActive,
       _isJournalReady = isJournalReady,
       _canConsume = canConsume,
       _onNavigate = onNavigate;

  static const Duration refreshInterval = Duration(minutes: 1);

  final Stream<ReminderNavigation> _opened;
  final Future<void> Function(
    JournalEntries entries,
    String language,
    bool redact,
  )
  _configure;
  final ReminderNavigation? Function() _takePending;
  final Future<bool> Function() _requestPermissionAfterSave;
  final Future<void> Function(bool redact) _setPrivacy;
  final JournalEntries Function() _entries;
  final String Function() _language;
  final bool Function() _isRedacted;
  final bool Function() _isActive;
  final bool Function() _isJournalReady;
  final bool Function() _canConsume;
  final void Function(ReminderNavigation event) _onNavigate;

  StreamSubscription<ReminderNavigation>? _sub;
  Timer? _timer;

  void attach() {
    _sub ??= _opened.listen((_) => consume());
    _timer ??= Timer.periodic(refreshInterval, (_) => refresh());
  }

  void refresh() {
    if (!_isActive() || !_isJournalReady()) return;
    unawaited(_configure(_entries(), _language(), _isRedacted()));
  }

  void consume() {
    if (!_canConsume()) return;
    final ReminderNavigation? event = _takePending();
    if (event == null) return;
    _onNavigate(event);
  }

  void handlePrivacyChange(bool redact) {
    if (!_isActive()) return;
    unawaited(
      _setPrivacy(redact).then((_) {
        if (!_isActive()) return;
        refresh();
        consume();
      }),
    );
  }

  Future<bool> requestPermissionAfterSave() => _requestPermissionAfterSave();

  void dispose() {
    unawaited(_sub?.cancel());
    _sub = null;
    _timer?.cancel();
    _timer = null;
  }
}
