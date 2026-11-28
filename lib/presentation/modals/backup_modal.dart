import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/constants/crypto_constants.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/crypto/backup_codec.dart';
import '../../core/crypto/encrypted_backup.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/i18n/backup_strings.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';
import '../../data/datasources/preferences.dart';
import '../../data/models/backup_model.dart';

import '../../domain/repositories/journal_repository.dart';
import '../../domain/services/backup_file_service.dart';
import 'app_dialog.dart';

// Geometri token'larından türetilen yerel yarıçaplar.
const double _radiusSm = MemoriaGeometry.modalRadiusCompact * .6; // 12

/// Son başarılı yedeklemenin ayarlarda kalıcı olarak gösterilen kaydı.
class BackupFileRecord {
  const BackupFileRecord({
    required this.name,
    required this.path,
    required this.bytes,
  });

  final String name;
  final String path;
  final int bytes;

  String encode() =>
      jsonEncode(<String, Object>{'name': name, 'path': path, 'bytes': bytes});

  static BackupFileRecord? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final String name = decoded['name'] as String? ?? '';
      if (name.isEmpty) return null;
      return BackupFileRecord(
        name: name,
        path: decoded['path'] as String? ?? '',
        bytes: decoded['bytes'] is int ? decoded['bytes'] as int : 0,
      );
    } on Object {
      return null;
    }
  }

  /// Tam yol yerine yalnızca üst dizin adı gösterilir.
  String get location {
    final String normalized = path.replaceAll(r'\', '/');
    final int slash = normalized.lastIndexOf('/');
    if (slash <= 0) return normalized;
    final String parent = normalized.substring(0, slash);
    final int parentSlash = parent.lastIndexOf('/');
    return parentSlash >= 0 ? parent.substring(parentSlash + 1) : parent;
  }

  String get sizeLabel {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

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
    maxWidth: MemoriaGeometry.backupDialogMaxWidth,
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
    BackupMode.reading => _b.readingTitle,
    BackupMode.invalid => _b.invalidTitle,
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
    MemoriaFeedback.kind(FeedbackKind.tap);
    setState(() {
      _error = message;
      _mode = invalid ? BackupMode.invalid : _mode;
      _busy = false;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    MemoriaFeedback.kind(FeedbackKind.nav);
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
          MemoriaFeedback.kind(FeedbackKind.commit);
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
          await _recordLastBackup(
            BackupFileRecord(
              name: fileName,
              path: savedPath,
              bytes: utf8.encode(content).length,
            ),
          );
          if (!mounted) return;
          MemoriaFeedback.kind(FeedbackKind.commit);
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

  Future<void> _recordLastBackup(BackupFileRecord record) async {
    final DateTime now = DateTime.now().toUtc();
    await widget.prefs.write(
      CryptoConstants.lastBackupKey,
      now.toIso8601String(),
    );
    await widget.prefs.write(
      CryptoConstants.lastBackupFileKey,
      record.encode(),
    );
  }

  String _backupFileName({required bool encrypted}) {
    final DateTime now = DateTime.now();
    final String day =
        '${now.year.toString().padLeft(4, '0')}-'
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
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _title,
                style: TextStyle(
                  color: extras.modalText,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (_busy)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: widget.tokens.highlight,
                ),
              ),
          ],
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
          _PasswordField(
            key: const Key('backup_password'),
            controller: _password,
            label: _b.password,
            tokens: widget.tokens,
            extras: extras,
            showLabel: _b.showPassword,
            hideLabel: _b.hidePassword,
            autofocus: true,
            enabled: !_busy,
          ),
        ],
        if (_mode == BackupMode.encrypted) ...<Widget>[
          const SizedBox(height: 10),
          _PasswordField(
            key: const Key('backup_confirm'),
            controller: _confirm,
            label: _b.confirmPassword,
            tokens: widget.tokens,
            extras: extras,
            showLabel: _b.showPassword,
            hideLabel: _b.hidePassword,
            enabled: !_busy,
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
              style: TextStyle(color: extras.modalSubtext, fontSize: 12),
            ),
          ],
        ],
        if (_error != null) ...<Widget>[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                color: widget.tokens.danger.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(_radiusSm),
                border: Border.all(
                  color: widget.tokens.danger.withValues(alpha: .5),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.error_outline,
                    size: 16,
                    color: widget.tokens.danger,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      key: const Key('backup_error'),
                      style: TextStyle(
                        color: widget.tokens.danger,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: MemoriaGeometry.minimumTouchTarget,
                child: OutlinedButton(
                  key: const Key('backup_cancel'),
                  onPressed: _busy
                      ? null
                      : () {
                          MemoriaFeedback.kind(FeedbackKind.nav);
                          Navigator.of(context).pop();
                        },
                  child: Text(_b.cancel),
                ),
              ),
            ),
            // Vite `!["reading","invalid"].includes(mode)` — bu durumlarda
            // gönder düğmesi tamamen gizlenir, pasif bırakılmaz.
            if (_mode != BackupMode.invalid && _mode != BackupMode.reading) ...[
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: MemoriaGeometry.minimumTouchTarget,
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
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Parola alanı + erişilebilir görünürlük düğmesi.
class _PasswordField extends StatefulWidget {
  const _PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.tokens,
    required this.extras,
    required this.showLabel,
    required this.hideLabel,
    required this.enabled,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final ThemeTokens tokens;
  final ThemeExtras extras;
  final String showLabel;
  final String hideLabel;
  final bool enabled;
  final bool autofocus;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = widget.tokens;
    final ThemeExtras extras = widget.extras;
    return TextField(
      key: widget.key,
      controller: widget.controller,
      autofocus: widget.autofocus,
      obscureText: _obscure,
      enabled: widget.enabled,
      maxLength: 1024,
      autocorrect: false,
      enableSuggestions: false,
      inputFormatters: <TextInputFormatter>[
        LengthLimitingTextInputFormatter(1024),
      ],
      style: TextStyle(color: extras.modalInputText),
      cursorColor: t.highlight,
      decoration: InputDecoration(
        labelText: widget.label,
        counterText: '',
        filled: true,
        fillColor: extras.modalInputBg,
        labelStyle: TextStyle(color: extras.modalSubtext),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusSm),
          borderSide: BorderSide(color: extras.modalInputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusSm),
          borderSide: BorderSide(
            color: t.highlight,
            width: MemoriaGeometry.focusBorderWidth,
          ),
        ),
        suffixIcon: Semantics(
          button: true,
          label: _obscure ? widget.showLabel : widget.hideLabel,
          child: SizedBox(
            width: MemoriaGeometry.minimumTouchTarget,
            height: MemoriaGeometry.minimumTouchTarget,
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 19,
                color: extras.modalSubtext,
              ),
              onPressed: () {
                MemoriaFeedback.kind(FeedbackKind.nav);
                setState(() => _obscure = !_obscure);
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Yedek JSON'unu yeniden üretmeden içe aktarma biçimine dönştürür.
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
    this.onCompleted,
  });

  final ThemeTokens tokens;
  final AppStrings strings;
  final BackupStrings backup;
  final String language;
  final JournalRepository repository;
  final PreferencesStore prefs;
  final BackupFileService files;
  final ValueChanged<String> onMessage;

  /// Başarılı yedekleme/geri yükleme sonrası reklam kadansına haber verir.
  /// Doğrudan `showInterstitial()` çağrısı yerine ana ekrandaki cadence
  /// motoruna yönlendirilir; böylece onay, günlük sınır ve 3-5 kuralı korunur.
  final VoidCallback? onCompleted;

  @override
  State<BackupActionsSection> createState() => _BackupActionsSectionState();
}

class _BackupActionsSectionState extends State<BackupActionsSection> {
  String? _lastBackup;
  BackupFileRecord? _lastFile;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadLastBackup());
  }

  Future<void> _loadLastBackup() async {
    final String? raw = await widget.prefs.read(CryptoConstants.lastBackupKey);
    final BackupFileRecord? file = BackupFileRecord.tryDecode(
      await widget.prefs.read(CryptoConstants.lastBackupFileKey),
    );
    if (!mounted) return;
    if (file != null) setState(() => _lastFile = file);
    if (raw == null || raw.isEmpty) return;
    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed == null) return;
    final DateTime local = parsed.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    setState(() {
      _lastBackup =
          '${local.year}-${two(local.month)}-${two(local.day)} '
          '${two(local.hour)}:${two(local.minute)}';
    });
  }

  Future<void> _run(BackupMode mode) async {
    if (_busy) return;
    MemoriaFeedback.kind(FeedbackKind.nav);
    setState(() => _busy = true);
    BackupPickedFile? picked;
    if (mode == BackupMode.review || mode == BackupMode.unlock) {
      try {
        picked = await widget.files.pick();
      } catch (error) {
        if (mounted) {
          setState(() => _busy = false);
          widget.onMessage(
            error is BackupTooLargeException
                ? widget.backup.tooLarge
                : widget.backup.invalid,
          );
        }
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
      widget.onCompleted?.call();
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
                borderRadius: BorderRadius.circular(_radiusSm),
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
            // Şifreli dışa aktarma güvenli varsayılan olarak ilk sırada;
            // şifresiz seçenek ikinci sırada ve kendi uyarı metniyle sunulur.
            Expanded(
              child: _backupButton(
                key: const Key('backup_encrypted'),
                label: widget.backup.actionLabel,
                sub: widget.backup.encryptedSub,
                icon: Icons.lock_outline,
                onTap: () => _run(BackupMode.encrypted),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _backupButton(
                key: const Key('backup_normal'),
                label: widget.backup.actionLabel,
                sub: widget.backup.normalSub,
                icon: Icons.file_download_outlined,
                onTap: () => _run(BackupMode.normal),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _backupButton(
                key: const Key('backup_restore'),
                label: widget.backup.restore,
                sub: widget.backup.restoreSub,
                icon: Icons.restore_rounded,
                onTap: () => _run(BackupMode.review),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          widget.backup.compatibility,
          style: TextStyle(color: t.secondaryText, fontSize: 11, height: 1.5),
        ),
        if (_lastBackup != null) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            '${widget.backup.lastBackup}$_lastBackup',
            style: TextStyle(color: t.secondaryText, fontSize: 11),
          ),
        ] else ...<Widget>[
          const SizedBox(height: 4),
          Semantics(
            liveRegion: true,
            child: Row(
              children: <Widget>[
                Icon(Icons.info_outline, size: 12, color: t.secondaryText),
                const SizedBox(width: 4),
                Text(
                  widget.backup.neverBackedUp,
                  style: TextStyle(color: t.secondaryText, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
        if (_lastFile != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              key: const Key('backup_last_file'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: t.accentSoft,
                borderRadius: BorderRadius.circular(_radiusSm),
                border: Border.all(color: t.extras.cardHeaderBorder),
              ),
              child: Text(
                widget.backup.savedFile(
                  _lastFile!.name,
                  _lastFile!.location,
                  _lastFile!.sizeLabel,
                ),
                style: TextStyle(
                  color: t.secondaryText,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ),
          ),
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
    return AnimatedScale(
      duration: motionDuration(context, MemoriaGeometry.toastIn),
      scale: _busy ? .97 : 1,
      child: Material(
        color: t.cardBg,
        borderRadius: BorderRadius.circular(_radiusSm),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(_radiusSm),
          onTap: _busy ? null : onTap,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: MemoriaGeometry.minimumTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radiusSm),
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
                    style: TextStyle(color: t.secondaryText, fontSize: 11),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
