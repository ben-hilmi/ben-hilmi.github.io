import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/crypto_constants.dart';
import 'package:memoria_flutter/core/crypto/backup_codec.dart';
import 'package:memoria_flutter/core/crypto/encrypted_backup.dart';
import 'package:memoria_flutter/core/i18n/backup_strings.dart';
import 'package:memoria_flutter/data/models/backup_model.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';

/// Vite `utils/encryptedBackup.js` birebir zarf/şifre testleri.
void main() {
  const languages = <String>['tr', 'en', 'de', 'ja', 'ko', 'zh', 'pt'];

  JournalEntries sampleEntries() => <String, List<JournalEntry>>{
        '2026-02-14': <JournalEntry>[
          const JournalEntry(id: 'a', time: '10:30', text: 'Şifreli anı'),
        ],
      };

  test('yedek sınırı yayınlanan AAB ile aynı: 100 MiB', () {
    expect(CryptoConstants.maxBackupBytes, 100 * 1024 * 1024);
    expect(EncryptedBackup.iterations, 600000);
    expect(EncryptedBackup.saltBytes, 16);
    expect(EncryptedBackup.ivBytes, 12);
    expect(
      EncryptedBackup.aad,
      'memoria-encrypted:v1:AES-256-GCM:PBKDF2-SHA256:600000',
    );
  });

  test('şifreleme zarfı tam alanları üretir', () async {
    const String password = 'guclu-bir-parola-123';
    final String plain = BackupCodec.encode(sampleEntries());
    final String envelope = await EncryptedBackup.encrypt(plain, password);
    final Map<String, dynamic> json =
        jsonDecode(envelope) as Map<String, dynamic>;

    expect(json['format'], 'memoria-encrypted');
    expect(json['version'], 1);
    expect(json['cipher'], 'AES-256-GCM');
    expect(json['kdf'], 'PBKDF2-SHA256');
    expect(json['iterations'], 600000);
    expect(base64.decode(json['salt'] as String).length, 16);
    expect(base64.decode(json['iv'] as String).length, 12);
    expect(base64.decode(json['data'] as String).length, greaterThan(16));
    expect(envelope.contains(plain), isFalse);
  });

  test('şifreli yedek doğru parolayla geri açılır', () async {
    const String password = 'guclu-bir-parola-123';
    final String plain = BackupCodec.encode(sampleEntries());
    final String envelope = await EncryptedBackup.encrypt(plain, password);
    final String opened = await EncryptedBackup.decrypt(envelope, password);

    final BackupModel model = BackupCodec.decode(opened);
    expect(model.entries['2026-02-14']!.single.text, 'Şifreli anı');
  });

  test('yanlış parola reddedilir ve veri değişmez', () async {
    const String password = 'guclu-bir-parola-123';
    final String plain = BackupCodec.encode(sampleEntries());
    final String envelope = await EncryptedBackup.encrypt(plain, password);

    expect(
      () => EncryptedBackup.decrypt(envelope, 'yanlis-parola-999'),
      throwsA(isA<WrongBackupPasswordException>()),
    );
  });

  test('bozuk zarf reddedilir', () {
    expect(
      () => EncryptedBackup.inspect('{"format":"memoria-encrypted"}'),
      throwsA(isA<InvalidBackupException>()),
    );
    expect(
      () => EncryptedBackup.inspect('geçersiz json'),
      throwsA(isA<InvalidBackupException>()),
    );
  });

  test('düz yedek inspect ile okunabilir', () {
    final String plain = BackupCodec.encode(sampleEntries());
    final EncryptedInspection info = EncryptedBackup.inspect(plain);
    expect(info.encrypted, isFalse);
    expect(info.model!.entries['2026-02-14']!.single.text, 'Şifreli anı');
  });

  test('BackupStrings 7 dilde de yedek başlığını üretir', () {
    for (final String language in languages) {
      final BackupStrings strings = BackupStrings(language);
      expect(strings.heading, isNotEmpty);
      expect(strings.restoreDetails(1, 2, 0), isNot(contains('{count}')));
      expect(strings.restoreDetails(1, 2, 3), isNot(contains('{dup}')));
      expect(strings.review(5), contains('5'));
      expect(strings.photosSkipped(2), contains('2'));
    }
  });

  test('Restore mesajında çakışma yoksa ek cümle kullanılmaz', () {
    const BackupStrings tr = BackupStrings('tr');
    expect(tr.restoreDetails(3, 2, 0), '3 anı aktarıldı, 2 anı zaten mevcut.');
    expect(tr.restoreDetails(3, 2, 1), contains('farklı sürüm'));
  });
}
