import 'package:cryptography/cryptography.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/app.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/crypto/pbkdf2.dart';
import 'package:memoria_flutter/core/error/global_error_handler.dart';
import 'package:memoria_flutter/data/datasources/biometric.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/repositories/ad_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/iap_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/security_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/theme_repository_impl.dart';
import 'package:memoria_flutter/domain/services/pdf_export_service.dart';

import '../helpers/in_memory_day_store.dart';

/// Widget testleri için hızlı PIN hasher'ı. Gerçek 210.000 iterasyonlu
/// doğrulama `test/unit/security_repository_test.dart` içinde yapılır.
PinHasher _fastHasher() => PinHasher(
  algorithm: Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 1, bits: 256),
);

Future<Widget> buildLockedApp({
  required InMemoryPreferencesStore preferences,
  required FakeBiometricAuthenticator biometrics,
}) async {
  final SecurityRepositoryImpl security = SecurityRepositoryImpl(
    preferences: preferences,
    secure: InMemorySecureKeyValueStore(),
    biometrics: biometrics,
    hasher: _fastHasher(),
  );
  await security.setPin('1234');
  return MemoriaApp(
    journalRepository: JournalRepositoryImpl(
      dayStore: InMemoryDayStore(),
      keyManager: KeyManager(InMemoryKeyStore()),
    ),
    themeRepository: ThemeRepositoryImpl(
      preferences: preferences,
      rewards: InMemorySecureKeyValueStore(),
    ),
    preferences: preferences,
    securityRepository: security,
    adRepository: FakeAdRepository(),
    iapRepository: FakeIapRepository(),
    crashReporter: CrashReporter(),
    pdfExport: const NoOpPdfExportService(),
  );
}

void main() {
  testWidgets('PIN varsa uygulama kilit ekranıyla açılır', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      await buildLockedApp(
        preferences: InMemoryPreferencesStore(),
        biometrics: FakeBiometricAuthenticator(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Memoria kilitli'), findsOneWidget);
    expect(find.byKey(const Key('deck_calendar_button')), findsNothing);
  });

  testWidgets('doğru PIN kilidi açar', (WidgetTester tester) async {
    await tester.pumpWidget(
      await buildLockedApp(
        preferences: InMemoryPreferencesStore(),
        biometrics: FakeBiometricAuthenticator(),
      ),
    );
    await tester.pumpAndSettle();

    for (final String digit in <String>['1', '2', '3', '4']) {
      await tester.tap(find.byKey(Key('lock_key_$digit')));
    }
    await tester.tap(find.byKey(const Key('lock_unlock')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('deck_calendar_button')), findsOneWidget);
    expect(find.text('Memoria kilitli'), findsNothing);
  });

  testWidgets('biyometrik doğrulama kilidi açar', (WidgetTester tester) async {
    await tester.pumpWidget(
      await buildLockedApp(
        preferences: InMemoryPreferencesStore(),
        biometrics: FakeBiometricAuthenticator(succeeds: true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('lock_key_☺')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('deck_calendar_button')), findsOneWidget);
  });
}
