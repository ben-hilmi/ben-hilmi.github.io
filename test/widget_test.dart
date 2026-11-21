import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/app.dart';
import 'package:memoria_flutter/app/app_dependencies.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/error/global_error_handler.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/repositories/ad_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/iap_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/security_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/theme_repository_impl.dart';
import 'package:memoria_flutter/domain/services/pdf_export_service.dart';

import 'helpers/in_memory_day_store.dart';

Widget buildTestApp() => MemoriaApp(
  journalRepository: JournalRepositoryImpl(
    dayStore: InMemoryDayStore(),
    keyManager: KeyManager(InMemoryKeyStore()),
  ),
  themeRepository: ThemeRepositoryImpl(
    preferences: InMemoryPreferencesStore(),
    rewards: InMemorySecureKeyValueStore(),
  ),
  preferences: InMemoryPreferencesStore(),
  securityRepository: const NoOpSecurityRepository(),
  adRepository: FakeAdRepository(),
  iapRepository: FakeIapRepository(),
  crashReporter: CrashReporter(),
  pdfExport: const NoOpPdfExportService(),
);

void main() {
  testWidgets('Uygulama kart destesi ve composer ile açılıyor', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('deck_calendar_button')), findsOneWidget);
    expect(find.byKey(const Key('composer_input')), findsOneWidget);
    expect(find.byKey(const Key('deck_calendar_button')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sayaç şablonu kaldırıldı', (WidgetTester tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.add), findsNothing);
    expect(
      find.text('You have pushed the button this many times'),
      findsNothing,
    );
  });

  testWidgets('tipli bağımlılık paketiyle uygulama açılıyor', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final CrashReporter reporter = CrashReporter();
    addTearDown(reporter.dispose);
    final AppDependencies dependencies = AppDependencies(
      journalRepository: JournalRepositoryImpl(
        dayStore: InMemoryDayStore(),
        keyManager: KeyManager(InMemoryKeyStore()),
      ),
      themeRepository: ThemeRepositoryImpl(
        preferences: prefs,
        rewards: InMemorySecureKeyValueStore(),
      ),
      preferences: prefs,
      securityRepository: const NoOpSecurityRepository(),
      adRepository: FakeAdRepository(),
      iapRepository: FakeIapRepository(),
      crashReporter: reporter,
      language: 'tr',
      pdfExport: const NoOpPdfExportService(),
    );

    await tester.pumpWidget(MemoriaApp.fromDependencies(dependencies));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('composer_input')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
