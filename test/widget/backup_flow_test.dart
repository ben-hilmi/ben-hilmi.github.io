import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/core/i18n/backup_strings.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';
import 'package:memoria_flutter/domain/repositories/journal_repository.dart';
import 'package:memoria_flutter/domain/services/backup_file_service.dart';
import 'package:memoria_flutter/presentation/modals/backup_modal.dart';

import '../helpers/in_memory_day_store.dart';

/// Vite `BackupActions.jsx` yedek alma / geri yükleme akış testleri.
void main() {
  const AppStrings tr = AppStrings('tr');
  const BackupStrings backup = BackupStrings('tr');

  JournalRepository repository() => JournalRepositoryImpl(
    dayStore: InMemoryDayStore(),
    keyManager: KeyManager(InMemoryKeyStore()),
  );

  Widget harness({
    required JournalRepository repository,
    required PreferencesStore prefs,
    required BackupFileService files,
    required BackupMode mode,
    BackupPickedFile? picked,
    ValueChanged<String?>? onResult,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (BuildContext context) => ElevatedButton(
            key: const Key('open_backup'),
            onPressed: () async {
              final String? result = await showBackupFlow(
                context: context,
                tokens: AppThemes.midnight,
                strings: tr,
                backupStrings: backup,
                language: 'tr',
                repository: repository,
                prefs: prefs,
                files: files,
                mode: mode,
                picked: picked,
              );
              onResult?.call(result);
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
  }

  testWidgets('normal yedek dosyayı kaydeder ve hazır mesajı döner', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final InMemoryBackupFileService files = InMemoryBackupFileService();
    String? message;
    await tester.pumpWidget(
      harness(
        repository: repository(),
        prefs: prefs,
        files: files,
        mode: BackupMode.normal,
        onResult: (String? value) => message = value,
      ),
    );
    await tester.tap(find.byKey(const Key('open_backup')));
    await tester.pumpAndSettle();
    expect(find.text(backup.plainWarning), findsOneWidget);

    await tester.tap(find.byKey(const Key('backup_submit')));
    await tester.pumpAndSettle();

    expect(message, backup.ready);
    expect(files.savedNames.single, startsWith('memoria_yedek_'));
    expect(await prefs.read('memoria_last_backup_at'), isNotNull);

    final BackupFileRecord? record = BackupFileRecord.tryDecode(
      await prefs.read('memoria_last_backup_file'),
    );
    expect(record, isNotNull);
    expect(record!.name, files.savedNames.single);
    expect(record.path, '/tmp/backup.json');
    expect(record.bytes, greaterThan(0));
  });

  testWidgets('son yedek dosyası ayarlarda kalıcı kart olarak görünür', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    await prefs.write(
      'memoria_last_backup_file',
      const BackupFileRecord(
        name: 'memoria_yedek_2026-11-28.json',
        path: '/storage/Downloads/Memoria/memoria_yedek_2026-11-28.json',
        bytes: 2048,
      ).encode(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BackupActionsSection(
            tokens: AppThemes.midnight,
            strings: tr,
            backup: backup,
            language: 'tr',
            repository: repository(),
            prefs: prefs,
            files: InMemoryBackupFileService(),
            onMessage: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('backup_last_file')), findsOneWidget);
    expect(
      find.textContaining('memoria_yedek_2026-11-28.json'),
      findsOneWidget,
    );
    expect(find.textContaining('Memoria'), findsWidgets);
    expect(find.textContaining('2.0 KB'), findsOneWidget);
  });

  testWidgets(
    'yedekleme tamamlanınca kadans haberini gönderir, hata halinde göndermez',
    (WidgetTester tester) async {
      final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
      final InMemoryBackupFileService files = InMemoryBackupFileService();
      int completed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BackupActionsSection(
              tokens: AppThemes.midnight,
              strings: tr,
              backup: backup,
              language: 'tr',
              repository: repository(),
              prefs: prefs,
              files: files,
              onMessage: (_) {},
              onCompleted: () => completed++,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('backup_normal')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('backup_submit')));
      await tester.pumpAndSettle();
      expect(completed, 1);

      await tester.tap(find.byKey(const Key('backup_encrypted')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('backup_password')), 'kisa');
      await tester.enterText(find.byKey(const Key('backup_confirm')), 'kisa');
      await tester.tap(find.byKey(const Key('backup_submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('backup_error')), findsOneWidget);
      expect(completed, 1);
    },
  );

  testWidgets('şifreli yedek parola kuralını zorunlu kılar', (
    WidgetTester tester,
  ) async {
    final InMemoryBackupFileService files = InMemoryBackupFileService();
    await tester.pumpWidget(
      harness(
        repository: repository(),
        prefs: InMemoryPreferencesStore(),
        files: files,
        mode: BackupMode.encrypted,
      ),
    );
    await tester.tap(find.byKey(const Key('open_backup')));
    await tester.pumpAndSettle();
    expect(find.text(backup.passwordHelp), findsOneWidget);

    await tester.enterText(find.byKey(const Key('backup_password')), 'kisa');
    await tester.enterText(find.byKey(const Key('backup_confirm')), 'kisa');
    await tester.tap(find.byKey(const Key('backup_submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('backup_error')), findsOneWidget);
    expect(files.savedNames, isEmpty);
  });

  testWidgets('geçersiz yedek dosyası özel hata mesajı gösterir', (
    WidgetTester tester,
  ) async {
    final InMemoryBackupFileService files = InMemoryBackupFileService(
      picked: const BackupPickedFile(
        name: 'bozuk.json',
        size: 20,
        content: 'bu-json-değil',
      ),
    );
    await tester.pumpWidget(
      harness(
        repository: repository(),
        prefs: InMemoryPreferencesStore(),
        files: files,
        mode: BackupMode.review,
        picked: files.picked,
      ),
    );
    await tester.tap(find.byKey(const Key('open_backup')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('backup_error')), findsOneWidget);
    expect(find.text(backup.invalid), findsOneWidget);
    expect(find.byKey(const Key('backup_submit')), findsNothing);
  });
}
