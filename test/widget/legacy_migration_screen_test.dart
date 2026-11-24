import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/data/datasources/local_database.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/migration/legacy_bridge.dart';
import 'package:memoria_flutter/data/migration/legacy_migration_service.dart';
import 'package:memoria_flutter/data/models/day_record.dart';
import 'package:memoria_flutter/presentation/screens/legacy_migration_screen.dart';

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
}) {
  return MaterialApp(
    home: LegacyMigrationScreen(
      preferences: preferences,
      dayStore: dayStore,
      keyManager: KeyManager(InMemoryKeyStore()),
      decryptor: _NoNativeLegacy(),
      onDone: onDone,
      secureStore: InMemorySecureKeyValueStore(),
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
    'depolama okunamazsa hata ayrıntısı ve yeniden deneme gösterilir',
    (WidgetTester tester) async {
      final List<MigrationResult> results = <MigrationResult>[];
      await tester.pumpWidget(
        _screen(
          preferences: InMemoryPreferencesStore(),
          dayStore: _BrokenDayStore(),
          onDone: results.add,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('migration_error_detail')), findsOneWidget);
      expect(find.text('LEGACY_STORAGE_READ_INTERRUPTED'), findsOneWidget);
      expect(results, isEmpty); // başarısızlık onDone tetiklemez

      await tester.tap(find.text(const AppStrings('tr').retry));
      await tester.pumpAndSettle();
      expect(find.text('LEGACY_STORAGE_READ_INTERRUPTED'), findsOneWidget);
      expect(results, isEmpty);
    },
  );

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
}
