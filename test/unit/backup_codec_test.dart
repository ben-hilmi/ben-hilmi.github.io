import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/crypto_constants.dart';
import 'package:memoria_flutter/core/crypto/backup_codec.dart';
import 'package:memoria_flutter/data/models/backup_model.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';

String _fixture(String name) => File('test/fixtures/$name').readAsStringSync();

JournalEntry _entry(String id, String time, String text) =>
    JournalEntry(id: id, time: time, text: text);

void main() {
  group('v120 yedek biçimleri', () {
    test('memoria-full v1 — entries, drafts ve trash okunuyor', () {
      final BackupModel backup = BackupCodec.decode(
        _fixture('memoria_full_v1.json'),
      );

      expect(backup.format, 'memoria-full');
      expect(backup.version, 1);
      expect(backup.entries['2026-11-18']!.length, 2);
      // v120'de id sayı olabilir; metne çevrilmelidir.
      expect(backup.entries['2026-11-18']!.first.id, '101');
      expect(backup.entries['2026-11-18']!.first.tags, <String>[
        'iş',
        'öncelik',
      ]);
      expect(
        backup.entries['2026-11-18']!.last.image,
        'data:image/png;base64,iVBORw0KGgo=',
      );
      expect(backup.drafts['2026-11-20']!.text, 'Yarın taslağı');
      expect(backup.trash.single.trashId, 't1');
      expect(backup.trash.single.entry.text, 'Silinen not');
    });

    test('memoria v2 — yalnızca entries okunuyor', () {
      final BackupModel backup = BackupCodec.decode(
        _fixture('memoria_v2.json'),
      );
      expect(backup.format, 'memoria');
      expect(backup.version, 2);
      expect(backup.entries['2026-11-18']!.single.text, 'Eski yedek notu');
      expect(backup.drafts, isEmpty);
      expect(backup.trash, isEmpty);
    });

    test('en eski düz entries haritası okunuyor', () {
      final BackupModel backup = BackupCodec.decode(
        _fixture('legacy_entries.json'),
      );
      expect(backup.entries['2026-11-18']!.single.id, 'raw-1');
    });

    test('encode → decode turu veriyi koruyor', () {
      final String content = BackupCodec.encode(<String, List<JournalEntry>>{
        '2026-11-18': <JournalEntry>[_entry('a', '12:00', 'Merhaba')],
      });
      final BackupModel decoded = BackupCodec.decode(content);
      expect(decoded.format, 'memoria-full');
      expect(decoded.version, 1);
      expect(decoded.entries['2026-11-18']!.single.text, 'Merhaba');
    });
  });

  group('Doğrulama', () {
    test('gerçek olmayan tarih reddediliyor', () {
      expect(
        () => BackupCodec.decode('{"2026-02-30":[]}'),
        throwsA(isA<InvalidBackupException>()),
      );
    });

    test('geçersiz saat / renk / fotoğraf / etiket reddediliyor', () {
      expect(
        () =>
            BackupCodec.decode('{"2026-11-18":[{"time":"25:00","text":"x"}]}'),
        throwsA(isA<InvalidBackupException>()),
      );
      expect(
        () => BackupCodec.decode(
          '{"2026-11-18":[{"time":"10:00","text":"x","color":"sage"}]}',
        ),
        throwsA(isA<InvalidBackupException>()),
      );
      expect(
        () => BackupCodec.decode(
          '{"2026-11-18":[{"time":"10:00","text":"x","image":"http://a"}]}',
        ),
        throwsA(isA<InvalidBackupException>()),
      );
      expect(
        () => BackupCodec.decode(
          '{"2026-11-18":[{"time":"10:00","text":"x","tags":['
          '${List<String>.filled(21, '"t"').join(',')}'
          ']}]}',
        ),
        throwsA(isA<InvalidBackupException>()),
      );
    });

    test('desteklenmeyen sürüm reddediliyor', () {
      expect(
        () => BackupCodec.decode('{"format":"memoria-full","version":2}'),
        throwsA(isA<InvalidBackupException>()),
      );
    });

    test('Yayınlanan AAB sınırı 100 MiB ve doğru uygulanıyor', () {
      expect(CryptoConstants.maxBackupBytes, 100 * 1024 * 1024);
      expect(BackupCodec.maxBytes, 100 * 1024 * 1024);
      expect(
        () => BackupCodec.decode('{}', sizeLimit: 1),
        throwsA(isA<BackupTooLargeException>()),
      );
    });
  });

  group('Birleştirme', () {
    test('aynı içerik duplicate, aynı id farklı içerik conflict', () {
      final JournalEntries current = <String, List<JournalEntry>>{
        '2026-11-18': <JournalEntry>[_entry('a', '09:00', 'x')],
      };
      final JournalEntries incoming = <String, List<JournalEntry>>{
        '2026-11-18': <JournalEntry>[
          _entry('a', '09:00', 'x'),
          _entry('a', '10:00', 'changed'),
        ],
      };

      final MergeResult result = BackupCodec.mergeBackup(current, incoming);
      expect(result.duplicates, 1);
      expect(result.conflicts, 1);
      expect(result.count, 1);
      expect(result.entries['2026-11-18']!.length, 2);
      expect(result.entries['2026-11-18']!.last.id, isNot('a'));
    });

    test('taslak çakışması kurtarılabilir çöp öğesine yazılıyor', () {
      const BackupModel incoming = BackupModel(
        format: 'memoria-full',
        version: 1,
        entries: <String, List<JournalEntry>>{},
        drafts: <String, DraftModel>{
          '2026-11-20': DraftModel(text: 'gelen taslak'),
        },
      );

      final MergeResult result = BackupCodec.mergeFull(
        const <String, List<JournalEntry>>{},
        <String, DraftModel>{
          '2026-11-20': const DraftModel(text: 'aktif taslak'),
        },
        const <TrashItem>[],
        incoming,
      );
      expect(result.draftConflicts, 1);
      expect(result.drafts['2026-11-20']!.text, 'aktif taslak');
      expect(result.trash.single.entry.id, 'restored-draft');
    });
  });
}
