import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/app.dart';
import 'package:memoria_flutter/app/app_dependencies.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/error/global_error_handler.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/repositories/iap_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/security_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/theme_repository_impl.dart';
import 'package:memoria_flutter/domain/repositories/ad_repository.dart';
import 'package:memoria_flutter/domain/repositories/iap_repository.dart';
import 'package:memoria_flutter/domain/services/pdf_export_service.dart';

import '../helpers/fake_ad_repository.dart';
import '../helpers/in_memory_day_store.dart';

AppDependencies _dependencies({
  required PreferencesStore preferences,
  required AdRepository ads,
  required IapRepository iap,
}) => AppDependencies(
  journalRepository: JournalRepositoryImpl(
    dayStore: InMemoryDayStore(),
    keyManager: KeyManager(InMemoryKeyStore()),
  ),
  themeRepository: ThemeRepositoryImpl(
    preferences: preferences,
    rewards: InMemorySecureKeyValueStore(),
  ),
  preferences: preferences,
  securityRepository: const NoOpSecurityRepository(),
  adRepository: ads,
  iapRepository: iap,
  crashReporter: CrashReporter(),
  language: 'tr',
  pdfExport: const NoOpPdfExportService(),
);

void main() {
  testWidgets('widget kaldırılınca servisler kapanır ve onDispose çalışır', (
    WidgetTester tester,
  ) async {
    final PreferencesStore preferences = InMemoryPreferencesStore();
    final FakeAdRepository ads = FakeAdRepository();
    final FakeIapRepository iap = FakeIapRepository();
    final Completer<void> adsClosed = Completer<void>();
    final Completer<void> iapClosed = Completer<void>();
    ads.nativeEvents.listen(null, onDone: adsClosed.complete);
    iap.purchased.listen(null, onDone: iapClosed.complete);

    int disposeCalls = 0;
    await tester.pumpWidget(
      MemoriaApp.fromDependencies(
        _dependencies(preferences: preferences, ads: ads, iap: iap),
        onDispose: () => disposeCalls++,
      ),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(disposeCalls, 1);
    expect(adsClosed.isCompleted, isTrue);
    expect(iapClosed.isCompleted, isTrue);
  });

  testWidgets(
    'onReady, MaterialLocalizations altındaki navigator context ile çağrılır',
    (WidgetTester tester) async {
      BuildContext? readyContext;
      await tester.pumpWidget(
        MemoriaApp.fromDependencies(
          _dependencies(
            preferences: InMemoryPreferencesStore(),
            ads: FakeAdRepository(),
            iap: FakeIapRepository(),
          ),
          onReady: (BuildContext context) => readyContext = context,
        ),
      );
      await tester.pumpAndSettle();

      expect(readyContext, isNotNull);
      expect(
        MaterialLocalizations.of(readyContext!),
        isA<MaterialLocalizations>(),
      );
      expect(Navigator.of(readyContext!), isA<NavigatorState>());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('onDispose verilmezse uygulama değişmeden kapanır', (
    WidgetTester tester,
  ) async {
    final PreferencesStore preferences = InMemoryPreferencesStore();
    await tester.pumpWidget(
      MemoriaApp.fromDependencies(
        _dependencies(
          preferences: preferences,
          ads: FakeAdRepository(),
          iap: FakeIapRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('composer_input')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
