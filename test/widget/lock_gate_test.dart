import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/i18n/lock_strings.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/repositories/security_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/theme_repository_impl.dart';
import 'package:memoria_flutter/domain/repositories/security_repository.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_bloc.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_event.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_mode.dart';
import 'package:memoria_flutter/presentation/blocs/theme/theme_bloc.dart';
import 'package:memoria_flutter/presentation/widgets/lock_gate.dart';
import 'package:memoria_flutter/presentation/widgets/lock_screen.dart';

class _FailingOnceSecurityRepository extends NoOpSecurityRepository {
  bool failInitialize = true;

  @override
  Future<void> initialize() async {
    if (failInitialize) throw StateError('platform failure');
  }
}

void main() {
  const Key privateKey = Key('private_content');

  Future<LockBloc> pumpGate(
    WidgetTester tester,
    InMemoryPreferencesStore prefs, {
    SecurityRepository repository = const NoOpSecurityRepository(),
  }) async {
    final LockBloc lockBloc = LockBloc(
      repository: repository,
      preferences: prefs,
    );
    final ThemeBloc themeBloc = ThemeBloc(
      repository: ThemeRepositoryImpl(
        preferences: prefs,
        rewards: InMemorySecureKeyValueStore(),
      ),
    );
    addTearDown(() {
      lockBloc.close();
      themeBloc.close();
    });

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<LockBloc>.value(value: lockBloc),
          BlocProvider<ThemeBloc>.value(value: themeBloc),
        ],
        child: const MaterialApp(
          home: LockGate(child: Text('özel içerik', key: privateKey)),
        ),
      ),
    );
    return lockBloc;
  }

  Future<void> settle(WidgetTester tester) async {
    // Sınırlı pump'lar yeterli; pumpAndSettle gereksiz yere uzayabiliyor.
    for (int i = 0; i < 8; i++) {
      await tester.pump();
    }
  }

  testWidgets('unknown durum PIN göstermez; init sonrası açılır', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final LockBloc lockBloc = await pumpGate(tester, prefs);

    expect(find.byKey(privateKey), findsNothing);
    expect(find.byType(LockScreen), findsNothing);
    expect(find.byKey(const Key('lock_gate_checking')), findsOneWidget);
    expect(find.text(LockStrings('tr').lockChecking), findsNothing);

    lockBloc.add(const LockAppStarted());
    await settle(tester);

    expect(find.byType(LockScreen), findsNothing);
    expect(find.byKey(const Key('lock_gate_checking')), findsNothing);
    expect(find.byKey(privateKey), findsOneWidget);
  });

  testWidgets('başlatma hatası PIN yerine retry ekranı gösterir', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final _FailingOnceSecurityRepository repository =
        _FailingOnceSecurityRepository();
    final LockBloc lockBloc = await pumpGate(
      tester,
      prefs,
      repository: repository,
    );

    lockBloc.add(const LockAppStarted());
    await settle(tester);

    expect(find.byKey(privateKey), findsNothing);
    expect(find.byType(LockScreen), findsNothing);
    expect(find.byKey(const Key('lock_gate_init_failed')), findsOneWidget);
    expect(find.byKey(const Key('lock_gate_retry')), findsOneWidget);

    repository.failInitialize = false;
    await tester.tap(find.byKey(const Key('lock_gate_retry')));
    await settle(tester);

    expect(find.byKey(const Key('lock_gate_init_failed')), findsNothing);
    expect(find.byType(LockScreen), findsNothing);
    expect(find.byKey(privateKey), findsOneWidget);
  });

  testWidgets('kesin pin modunda kilit ekranı çizilir', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    await prefs.write(AppConstants.prefLockMode, LockMode.pin.value);
    final LockBloc lockBloc = await pumpGate(tester, prefs);

    lockBloc.add(const LockAppStarted());
    await settle(tester);

    expect(find.byKey(privateKey), findsNothing);
    expect(find.byKey(const Key('lock_gate_checking')), findsNothing);
    expect(find.byType(LockScreen), findsOneWidget);
  });
}
