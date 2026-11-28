import 'dart:async';

import 'package:cryptography/cryptography.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/app.dart';
import 'package:memoria_flutter/app/app_dependencies.dart';
import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/crypto/pbkdf2.dart';
import 'package:memoria_flutter/core/error/global_error_handler.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/data/datasources/biometric.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/repositories/iap_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/security_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/theme_repository_impl.dart';
import 'package:memoria_flutter/domain/services/pdf_export_service.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_bloc.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_event.dart';

import '../helpers/fake_ad_repository.dart';
import '../helpers/in_memory_day_store.dart';

/// Widget testleri için hızlı PIN hasher'ı. Gerçek 210.000 iterasyonlu
/// doğrulama `test/unit/security_repository_test.dart` içinde yapılır.
PinHasher _fastHasher() => PinHasher(
  algorithm: Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 1, bits: 256),
);

Future<Widget> buildLockedApp({
  required InMemoryPreferencesStore preferences,
  required FakeBiometricAuthenticator biometrics,
  Future<bool> Function(BuildContext context)? onRestoreBackup,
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
    onRestoreBackup: onRestoreBackup,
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

  test('fromDependencies PIN kurtarma geri çağrısını korur', () {
    final InMemoryPreferencesStore preferences = InMemoryPreferencesStore();
    Future<bool> restore(BuildContext context) async => true;
    final MemoriaApp app = MemoriaApp.fromDependencies(
      AppDependencies(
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
        adRepository: FakeAdRepository(),
        iapRepository: FakeIapRepository(),
        crashReporter: CrashReporter(),
        language: 'tr',
        pdfExport: const NoOpPdfExportService(),
      ),
      onRestoreBackup: restore,
    );

    expect(app.onRestoreBackup, same(restore));
  });

  testWidgets('PIN kurtarma yedekten geri yükleme eylemini sunar', (
    WidgetTester tester,
  ) async {
    bool restoreCalled = false;
    await tester.pumpWidget(
      await buildLockedApp(
        preferences: InMemoryPreferencesStore(),
        biometrics: FakeBiometricAuthenticator(),
        onRestoreBackup: (_) async {
          restoreCalled = true;
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();

    // Düğme 600px test yüzeyinin altında kalıyor; jest yerine doğrudan
    // onPressed çağrısı dialog mantığını izole eder.
    final TextButton forgot = tester.widget<TextButton>(
      find.byKey(const Key('lock_forgot_pin')),
    );
    forgot.onPressed!();
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget, reason: 'dialog should open');
    expect(find.text(AppStrings.tr.forgotPinDialogTitle), findsOneWidget);
    expect(find.byKey(const Key('lock_forgot_restore')), findsOneWidget);
    expect(find.text(AppStrings.tr.restoreFromBackup), findsOneWidget);

    await tester.tap(find.byKey(const Key('lock_forgot_restore')));
    await tester.pumpAndSettle();

    expect(restoreCalled, isTrue);
    expect(find.byKey(const Key('lock_forgot_pin')), findsOneWidget);
  });

  testWidgets('PIN kurtarma başarılıysa kilidi kaldırır', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore preferences = InMemoryPreferencesStore();
    await tester.pumpWidget(
      await buildLockedApp(
        preferences: preferences,
        biometrics: FakeBiometricAuthenticator(),
        // Uygulamanın gerçek geri yükleme geri çağrısı bu olayı gönderir.
        onRestoreBackup: (BuildContext ctx) async {
          final Completer<bool> cleared = Completer<bool>();
          ctx.read<LockBloc>().add(LockPinCleared(completion: cleared));
          return cleared.future;
        },
      ),
    );
    await tester.pumpAndSettle();

    final TextButton forgot = tester.widget<TextButton>(
      find.byKey(const Key('lock_forgot_pin')),
    );
    forgot.onPressed!();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lock_forgot_restore')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('deck_calendar_button')), findsOneWidget);
    expect(find.text('Memoria kilitli'), findsNothing);
    expect(await preferences.read(AppConstants.prefLockMode), 'off');
  });

  testWidgets('PIN kurtarma iptal edilirse kilit değişmez', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore preferences = InMemoryPreferencesStore();
    bool restoreCalled = false;
    await tester.pumpWidget(
      await buildLockedApp(
        preferences: preferences,
        biometrics: FakeBiometricAuthenticator(),
        onRestoreBackup: (_) async {
          restoreCalled = true;
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();

    final TextButton forgot = tester.widget<TextButton>(
      find.byKey(const Key('lock_forgot_pin')),
    );
    forgot.onPressed!();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lock_forgot_cancel')));
    await tester.pumpAndSettle();

    expect(restoreCalled, isFalse);
    expect(find.text('Memoria kilitli'), findsOneWidget);
    expect(await preferences.read(AppConstants.prefLockMode), isNot('off'));
  });

  testWidgets('biyometrik doğrulama kilidi açar', (WidgetTester tester) async {
    await tester.pumpWidget(
      await buildLockedApp(
        preferences: InMemoryPreferencesStore(),
        biometrics: FakeBiometricAuthenticator(succeeds: true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('lock_key_biometric')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('deck_calendar_button')), findsOneWidget);
  });
}
