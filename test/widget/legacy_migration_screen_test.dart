import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/data/datasources/local_database.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/migration/legacy_bridge.dart';
import 'package:memoria_flutter/data/migration/legacy_migration_service.dart';
import 'package:memoria_flutter/data/models/day_record.dart';
import 'package:memoria_flutter/presentation/screens/legacy_migration_screen.dart';
import 'package:memoria_flutter/presentation/widgets/memoria_toast.dart';

import '../helpers/in_memory_day_store.dart';

class _NoNativeLegacy implements LegacyKeystoreDecryptor {
  @override
  Future<bool> hasLegacyWebViewData() async => false;

  @override
  Future<String> decrypt({
    required String dateKey,
    required String iv,
    required String data,
  }) async => '[]';
}

class _PendingDayStore implements DayStore {
  final Completer<String?> _never = Completer<String?>();

  @override
  Future<void> upsertDay(DayRecord record) async {}

  @override
  Future<Map<String, DayRecord>> readAllDays() async => <String, DayRecord>{};

  @override
  Future<void> deleteDay(String dateKey) async {}

  @override
  Future<void> setMeta(String key, String value) async {}

  @override
  Future<String?> getMeta(String key) => _never.future;
}

class _BrokenDayStore implements DayStore {
  @override
  Future<void> upsertDay(DayRecord record) async =>
      throw StateError('storage unavailable');

  @override
  Future<Map<String, DayRecord>> readAllDays() async =>
      throw StateError('storage unavailable');

  @override
  Future<void> deleteDay(String dateKey) async =>
      throw StateError('storage unavailable');

  @override
  Future<void> setMeta(String key, String value) async =>
      throw StateError('storage unavailable');

  @override
  Future<String?> getMeta(String key) async =>
      throw StateError('storage unavailable');
}

Widget _screen({
  required PreferencesStore preferences,
  required DayStore dayStore,
  required void Function(MigrationResult result) onDone,
  VoidCallback? onContinue,
  String? initialLanguage,
}) {
  final MemoriaToastController toasts = MemoriaToastController();
  addTearDown(toasts.dispose);
  return MemoriaToastScope(
    controller: toasts,
    child: MaterialApp(
      home: Stack(
        children: <Widget>[
          LegacyMigrationScreen(
            preferences: preferences,
            dayStore: dayStore,
            keyManager: KeyManager(InMemoryKeyStore()),
            decryptor: _NoNativeLegacy(),
            onDone: onDone,
            onContinue: onContinue,
            initialLanguage: initialLanguage,
            secureStore: InMemorySecureKeyValueStore(),
          ),
          MemoriaToastHost(controller: toasts, tokens: AppThemes.midnight),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('eski veri yoksa yükleme ekranı başarıyla tamamlanır', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore preferences = InMemoryPreferencesStore(
      <String, String>{AppConstants.prefLanguage: 'en'},
    );
    final List<MigrationResult> results = <MigrationResult>[];

    await tester.pumpWidget(
      _screen(
        preferences: preferences,
        dayStore: InMemoryDayStore(),
        onDone: results.add,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(const AppStrings('en').migrationSuccess), findsWidgets);
    expect(results, hasLength(1));
    expect(results.single.status, MigrationStatus.noLegacyData);
    expect(await preferences.read(LegacyMigrationService.flagKey), 'true');
  });

  testWidgets(
    'depolama okunamazsa güvenli hata mesajı ve kurtarma eylemleri gösterilir',
    (WidgetTester tester) async {
      // Kurtarma düğmeleri eklendiğinde kart 600dp ekrana sığmaz; test
      // yüzeyini büyüterek gerçek cihazdaki kaydırılabilir alanı taklit et.
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final AppStrings strings = const AppStrings('tr');
      final List<MigrationResult> results = <MigrationResult>[];
      final List<MethodCall> platformCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          platformCalls.add(call);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      int continueCount = 0;
      await tester.pumpWidget(
        _screen(
          preferences: InMemoryPreferencesStore(),
          dayStore: _BrokenDayStore(),
          onDone: results.add,
          onContinue: () => continueCount++,
        ),
      );
      await tester.pumpAndSettle();

      // Ham tanılama kodu kullanıcıya gösterilmez; yalnızca kopyalanabilir.
      expect(find.text('LEGACY_STORAGE_READ_INTERRUPTED'), findsNothing);
      expect(find.text(strings.migrationBackupHint), findsOneWidget);
      expect(find.text(strings.copyDetails), findsOneWidget);
      expect(find.text(strings.migrationContinue), findsOneWidget);
      expect(results, isEmpty); // başarısızlık onDone tetiklemez

      await tester.tap(find.text(strings.copyDetails));
      await tester.pumpAndSettle();
      expect(
        platformCalls.any(
          (MethodCall call) => call.method == 'Clipboard.setData',
        ),
        isTrue,
      );
      expect(find.text(strings.copySuccess), findsOneWidget);

      // A18 — kurtarma desteği uydurma bir URI değil, uygulama içi yardım.
      expect(find.byKey(const Key('migration_recovery_help')), findsOneWidget);
      await tester.tap(find.byKey(const Key('migration_recovery_help')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('migration_recovery_help_close')),
        findsOneWidget,
      );
      expect(find.textContaining(strings.restoreFromBackup), findsOneWidget);
      await tester.tap(find.byKey(const Key('migration_recovery_help_close')));
      await tester.pumpAndSettle();

      await tester.tap(find.text(strings.retry));
      await tester.pumpAndSettle();
      expect(find.text('LEGACY_STORAGE_READ_INTERRUPTED'), findsNothing);
      expect(results, isEmpty);
      expect(continueCount, 0);

      await tester.tap(find.text(strings.migrationContinue));
      await tester.pumpAndSettle();
      expect(continueCount, 1);
      expect(results, isEmpty); // elle devam, migrasyonu tamamlamaz
    },
  );

  testWidgets('devam geri çağrısı verilmezse devam düğmesi gizlidir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _screen(
        preferences: InMemoryPreferencesStore(),
        dayStore: _BrokenDayStore(),
        onDone: (_) {},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(const AppStrings('tr').migrationContinue), findsNothing);
    expect(find.text(const AppStrings('tr').copyDetails), findsOneWidget);
  });

  testWidgets('azaltılmış harekette ilerleme çubuğu sabit değerdedir', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(
      _screen(
        preferences: InMemoryPreferencesStore(),
        dayStore: _PendingDayStore(),
        onDone: (_) {},
      ),
    );
    await tester.pumpAndSettle();

    final LinearProgressIndicator progress = tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
    expect(progress.value, 0.45);
  });

  testWidgets('geçen süre gösterilir ve iptal onayla sonuçlanır', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final AppStrings strings = const AppStrings('en');
    final List<MigrationResult> results = <MigrationResult>[];
    int continueCount = 0;

    await tester.pumpWidget(
      _screen(
        preferences: InMemoryPreferencesStore(<String, String>{
          AppConstants.prefLanguage: 'en',
        }),
        dayStore: _PendingDayStore(),
        onDone: results.add,
        onContinue: () => continueCount++,
        initialLanguage: 'en',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(strings.migrationElapsed(0)), findsOneWidget);
    expect(find.byKey(const Key('migration_cancel')), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text(strings.migrationElapsed(1)), findsOneWidget);

    await tester.tap(find.byKey(const Key('migration_cancel')));
    await tester.pumpAndSettle();
    expect(find.text(strings.migrationExitTitle), findsOneWidget);
    expect(find.text(strings.migrationExitDesc), findsOneWidget);

    await tester.tap(find.byKey(const Key('migration_exit_confirm')));
    await tester.pumpAndSettle();
    expect(find.text(strings.migrationCancelled), findsOneWidget);
    expect(find.text('LEGACY_EXPORT_CANCELLED'), findsNothing);
    expect(results, isEmpty);
    expect(continueCount, 0);
  });

  testWidgets('geri tuşu aktarımı doğrudan durdurmaz', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final AppStrings strings = const AppStrings('tr');
    await tester.pumpWidget(
      _screen(
        preferences: InMemoryPreferencesStore(),
        dayStore: _PendingDayStore(),
        onDone: (_) {},
      ),
    );
    await tester.pumpAndSettle();

    final PopScope scope = tester.widget<PopScope>(
      find.byKey(const Key('migration_pop_scope')),
    );
    scope.onPopInvokedWithResult!(false, null);
    await tester.pumpAndSettle();

    expect(find.text(strings.migrationExitTitle), findsOneWidget);
    await tester.tap(find.byKey(const Key('migration_exit_dismiss')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('migration_cancel')), findsOneWidget);
    expect(find.text(strings.migrationCancelled), findsNothing);
  });

  testWidgets('başlangıç dili tercih okunmadan önce uygulanır', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      _screen(
        preferences: InMemoryPreferencesStore(),
        dayStore: _PendingDayStore(),
        onDone: (_) {},
        initialLanguage: 'de',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(const AppStrings('de').migrationChecking), findsOneWidget);
    expect(find.text(const AppStrings('tr').migrationChecking), findsNothing);
  });
}
