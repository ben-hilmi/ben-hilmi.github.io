import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/crypto_constants.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/crypto/backup_codec.dart';
import '../../core/crypto/encrypted_backup.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/i18n/backup_strings.dart';
import '../../data/datasources/preferences.dart';
import '../../data/models/backup_model.dart';
import '../../domain/repositories/journal_repository.dart';
import '../../domain/services/backup_file_service.dart';
import 'app_dialog.dart';

/// Vite `BackupActions.jsx` karşılığı: yedek alma / geri yükleme akışı.
///
/// Dönüş değeri, çağıran tarafın ayarlar adasında göstereceği kısa mesajdır.
Future<String?> showBackupFlow({
  required BuildContext context,
  required ThemeTokens tokens,
  required AppStrings strings,
  required BackupStrings backupStrings,
  required String language,
  required JournalRepository repository,
  required PreferencesStore prefs,
  required BackupFileService files,
  required BackupMode mode,
  BackupPickedFile? picked,
}) {
  return showMemoriaDialog<String>(
    context: context,
    tokens: tokens,
    semanticLabel: backupStrings.heading,
    maxWidth: 380,
    alignment: Alignment.center,
    barrierDismissible: false,
    builder: (BuildContext context) => BackupFlowDialog(
      tokens: tokens,
      strings: strings,
      backup: backupStrings,
      language: language,
      repository: repository,
      prefs: prefs,
      files: files,
      initialMode: mode,
      picked: picked,
    ),
  );
}

enum BackupMode { normal, encrypted, unlock, review, reading, invalid }

class BackupFlowDialog extends StatefulWidget {
  const BackupFlowDialog({
    super.key,
    required this.tokens,
    required this.strings,
    required this.backup,
    required this.language,
    required this.repository,
    required this.prefs,
    required this.files,
    required this.initialMode,
    this.picked,
  });

  final ThemeTokens tokens;
  final AppStrings strings;
  final BackupStrings backup;
  final String language;
  final JournalRepository repository;
  final PreferencesStore prefs;
  final BackupFileService files;
  final BackupMode initialMode;
  final BackupPickedFile? picked;

  @override
  State<BackupFlowDialog> createState() => _BackupFlowDialogState();
}

class _BackupFlowDialogState extends State<BackupFlowDialog> {
  late BackupMode _mode;
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  String? _error;
  bool _busy = false;
  String _fileName = '';
  String _content = '';
  String _importContent = '';
  BackupModel? _model;
  int _count = 0;
  int _skippedPhotos = 0;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    if (widget.picked != null) {
      unawaited(_processPicked(widget.picked!));
    }
  }

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  BackupStrings get _b => widget.backup;

  String get _title => switch (_mode) {
        BackupMode.encrypted => _b.encryptedTitle,
        BackupMode.normal => _b.normalTitle,
        BackupMode.unlock => _b.unlockTitle,
        BackupMode.review => _b.restore,
        _ => _b.restore,
      };

  Future<void> _processPicked(BackupPickedFile file) async {
    setState(() {
      _busy = true;
      _error = null;
      _mode = BackupMode.reading;
      _fileName = file.name;
    });
    try {
      if (file.size > CryptoConstants.maxBackupBytes) {
        throw const BackupTooLargeException();
      }
      final EncryptedInspection info = EncryptedBackup.inspect(
        file.content,
        decodeCiphertext: false,
      );
      if (info.encrypted) {
        setState(() {
          _content = file.content;
          _mode = BackupMode.unlock;
        });
        return;
      }
      _importContent = file.content;
      _enterReview(info.model!, 0);
    } on BackupTooLargeException {
      _fail(_b.tooLarge, invalid: true);
    } on InvalidBackupException {
      _fail(_b.invalid, invalid: true);
    } catch (_) {
      _fail(_b.invalid, invalid: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _enterReview(BackupModel model, int skippedPhotos) {
    if (!mounted) return;
    final int total = model.entries.values.fold<int>(
      0,
      (int sum, List<dynamic> list) => sum + list.length,
    );
    if (total == 0) {
      _fail(_b.empty, invalid: true);
      return;
    }
    setState(() {
      _model = model;
      _count = total;
      _skippedPhotos = skippedPhotos;
      _content = '';
      _password.clear();
      _confirm.clear();
      _mode = BackupMode.review;
      _error = null;
    });
  }

  void _fail(String message, {bool invalid = false}) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _mode = invalid ? BackupMode.invalid : _mode;
      _busy = false;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _error = null);
    if (_mode == BackupMode.encrypted) {
      final String password = _password.text;
      if (password.length < 10 ||
          password.length > 1024 ||
          password != _confirm.text) {
        setState(() => _error = _b.passwordRule);
        return;
      }
    }
    if (_mode == BackupMode.unlock && _password.text.isEmpty) {
      setState(() => _error = _b.enterPassword);
      return;
    }
    setState(() => _busy = true);
    try {
      switch (_mode) {
        case BackupMode.unlock:
          final String plain = await EncryptedBackup.decrypt(
            _content,
            _password.text,
          );
          if (!mounted) return;
          _importContent = plain;
          _enterReview(BackupCodec.decode(plain), _skippedPhotos);
          return;
        case BackupMode.review:
          if (_model == null) throw const InvalidBackupException('EMPTY');
          final ImportSummary result = await widget.repository.importBackup(
            widget.picked != null
                ? _plainContentForImport()
                : _encodedModelForImport(),
          );
          if (!mounted) return;
          Navigator.of(context).pop<String>(
            _b.restoreDetails(
              result.added,
              result.duplicates,
              result.conflicts,
            ),
          );
          return;
        case BackupMode.normal:
        case BackupMode.encrypted:
          final BackupResult result = await widget.repository.exportBackup();
          final String fileName = _backupFileName(
            encrypted: _mode == BackupMode.encrypted,
          );
          final String content = _mode == BackupMode.encrypted
              ? await EncryptedBackup.encrypt(result.content, _password.text)
              : result.content;
          final String? savedPath = await widget.files.save(fileName, content);
          // Vite `result !== false` — kaydetme iptal edilirse hiçbir şey
          // kaydedilmez ve hazır mesajı gösterilmez.
          if (savedPath == null) {
            if (mounted) Navigator.of(context).pop();
            return;
          }
          await _recordLastBackup();
          if (!mounted) return;
          Navigator.of(context).pop<String>(_b.ready);
          return;
        default:
          return;
      }
    } on BackupTooLargeException {
      _fail(_b.tooLarge);
    } on WrongBackupPasswordException {
      _fail(_b.wrongPassword);
    } on InvalidBackupException catch (e) {
      _fail(e.message == 'EMPTY' ? _b.empty : _b.invalid);
    } catch (_) {
      _fail(_b.failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Dosyadan okunan içerik zaten düz JSON ise doğrudan içe aktarılır;
  /// şifreliyse çözülmüş metin [_content] içinde tutulur.
  String _plainContentForImport() =>
      _importContent.isNotEmpty ? _importContent : jsonEncodeModel(_model!);

  String _encodedModelForImport() => jsonEncodeModel(_model!);

  Future<void> _recordLastBackup() async {
    final DateTime now = DateTime.now().toUtc();
    await widget.prefs.write(
      CryptoConstants.lastBackupKey,
      now.toIso8601String(),
    );
  }

  String _backupFileName({required bool encrypted}) {
    final DateTime now = DateTime.now();
    final String day = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    return 'memoria_${encrypted ? 'sifreli_yedek' : 'yedek'}_$day.json';
  }

  @override
  Widget build(BuildContext context) {
    final ThemeExtras extras = widget.tokens.extras;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          _title,
          style: TextStyle(
            color: extras.modalText,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (_fileName.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _fileName,
            style: TextStyle(color: extras.modalSubtext, fontSize: 12),
          ),
        ],
        if (_mode == BackupMode.encrypted) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            _b.passwordHelp,
            style: TextStyle(
              color: extras.modalSubtext,
              fontSize: 13,
              height: 1.6,
            ),
          ),
        ],
        if (_mode == BackupMode.normal) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            _b.plainWarning,
            style: TextStyle(
              color: extras.modalSubtext,
              fontSize: 13,
              height: 1.6,
            ),
          ),
        ],
        if (_mode == BackupMode.encrypted || _mode == BackupMode.unlock) ...[
          const SizedBox(height: 10),
          _field(
            controller: _password,
            label: _b.password,
            extras: extras,
            key: const Key('backup_password'),
            autofocus: true,
          ),
        ],
        if (_mode == BackupMode.encrypted) ...<Widget>[
          const SizedBox(height: 10),
          _field(
            controller: _confirm,
            label: _b.confirmPassword,
            extras: extras,
            key: const Key('backup_confirm'),
          ),
        ],
        if (_mode == BackupMode.review) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            _b.review(_count),
            style: TextStyle(
              color: extras.modalText,
              fontSize: 13,
              height: 1.6,
            ),
          ),
          if (_skippedPhotos > 0) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              _b.photosSkipped(_skippedPhotos),
              style: TextStyle(color: extras.modalSubtext, fontSize: 12.5),
            ),
          ],
        ],
        if (_error != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            _error!,
            key: const Key('backup_error'),
            style: TextStyle(
              color: extras.modalText,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton(
                key: const Key('backup_cancel'),
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                child: Text(_b.cancel),
              ),
            ),
            // Vite `!["reading","invalid"].includes(mode)` — bu durumlarda
            // gönder düğmesi tamamen gizlenir, pasif bırakılmaz.
            if (_mode != BackupMode.invalid && _mode != BackupMode.reading) ...[
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const Key('backup_submit'),
                  onPressed: _busy ? null : _submit,
                  child: Text(
                    _busy
                        ? _b.working
                        : switch (_mode) {
                            BackupMode.unlock => _b.unlock,
                            BackupMode.review => _b.merge,
                            BackupMode.encrypted => _b.download,
                            _ => _b.download,
                          },
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required ThemeExtras extras,
    required Key key,
    bool autofocus = false,
  }) {
    return TextField(
      key: key,
      controller: controller,
      autofocus: autofocus,
      obscureText: true,
      enabled: !_busy,
      maxLength: 1024,
      autocorrect: false,
      enableSuggestions: false,
      inputFormatters: <TextInputFormatter>[
        LengthLimitingTextInputFormatter(1024),
      ],
      style: TextStyle(color: extras.modalInputText),
      cursorColor: widget.tokens.highlight,
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        filled: true,
        fillColor: extras.modalInputBg,
        labelStyle: TextStyle(color: extras.modalSubtext),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: extras.modalInputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: widget.tokens.highlight, width: 1.2),
        ),
      ),
    );
  }
}

/// Yedek JSON'unu yeniden üretmeden içe aktarma biçimine dönüştürür.
/// [BackupModel] zaten doğrulanmış olduğundan `BackupCodec.encode` kullanılır.
String jsonEncodeModel(BackupModel model) => BackupCodec.encode(
      model.entries,
      drafts: model.drafts,
      trash: model.trash,
      exportedAt: model.exportedAt,
    );

/// Vite `BackupActions.jsx` — ayarlar adasındaki üç eylem düğmesi.
class BackupActionsSection extends StatefulWidget {
  const BackupActionsSection({
    super.key,
    required this.tokens,
    required this.strings,
    required this.backup,
    required this.language,
    required this.repository,
    required this.prefs,
    required this.files,
    required this.onMessage,
  });

  final ThemeTokens tokens;
  final AppStrings strings;
  final BackupStrings backup;
  final String language;
  final JournalRepository repository;
  final PreferencesStore prefs;
  final BackupFileService files;
  final ValueChanged<String> onMessage;

  @override
  State<BackupActionsSection> createState() => _BackupActionsSectionState();
}

class _BackupActionsSectionState extends State<BackupActionsSection> {
  String? _lastBackup;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadLastBackup());
  }

  Future<void> _loadLastBackup() async {
    final String? raw = await widget.prefs.read(CryptoConstants.lastBackupKey);
    if (!mounted || raw == null || raw.isEmpty) return;
    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed == null) return;
    final DateTime local = parsed.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    setState(() {
      _lastBackup = '${local.year}-${two(local.month)}-${two(local.day)} '
          '${two(local.hour)}:${two(local.minute)}';
    });
  }

  Future<void> _run(BackupMode mode) async {
    if (_busy) return;
    setState(() => _busy = true);
    BackupPickedFile? picked;
    if (mode == BackupMode.review || mode == BackupMode.unlock) {
      try {
        picked = await widget.files.pick();
      } catch (_) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      if (picked == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
    }
    if (!mounted) return;
    final String? message = await showBackupFlow(
      context: context,
      tokens: widget.tokens,
      strings: widget.strings,
      backupStrings: widget.backup,
      language: widget.language,
      repository: widget.repository,
      prefs: widget.prefs,
      files: widget.files,
      mode: mode,
      picked: picked,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (message != null && message.isNotEmpty) {
      widget.onMessage(message);
      unawaited(_loadLastBackup());
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = widget.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: t.accentSoft,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: t.extras.cardHeaderBorder),
              ),
              child: Icon(
                Icons.backup_rounded,
                size: 15,
                color: t.accentStrong,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.backup.heading,
                style: TextStyle(
                  color: t.entryText,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: _backupButton(
                key: const Key('backup_normal'),
                label: widget.language == 'tr'
                    ? 'Yedekle'
                    : widget.backup.normalButton,
                sub: widget.language == 'tr' ? 'Normal' : '',
                icon: Icons.file_download_outlined,
                onTap: () => _run(BackupMode.normal),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _backupButton(
                key: const Key('backup_encrypted'),
                label: widget.language == 'tr'
                    ? 'Yedekle'
                    : widget.backup.encryptedButton,
                sub: widget.language == 'tr' ? 'Şifreli' : '',
                icon: Icons.lock_outline,
                onTap: () => _run(BackupMode.encrypted),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _backupButton(
                key: const Key('backup_restore'),
                label: widget.language == 'tr'
                    ? 'Geri yükle'
                    : widget.backup.restore,
                sub: widget.language == 'tr' ? 'Yedekten' : '',
                icon: Icons.restore_rounded,
                onTap: () => _run(BackupMode.review),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          widget.backup.compatibility,
          style: TextStyle(
            color: t.secondaryText,
            fontSize: 11.5,
            height: 1.5,
          ),
        ),
        if (_lastBackup != null) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            '${widget.backup.lastBackup}$_lastBackup',
            style: TextStyle(color: t.secondaryText, fontSize: 11.5),
          ),
        ],
      ],
    );
  }

  Widget _backupButton({
    required Key key,
    required String label,
    required String sub,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final ThemeTokens t = widget.tokens;
    return Material(
      color: t.cardBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(12),
        onTap: _busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.extras.cardHeaderBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 16, color: t.highlight),
              const SizedBox(height: 3),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.entryText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (sub.isNotEmpty)
                Text(
                  sub,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.secondaryText, fontSize: 10.5),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
