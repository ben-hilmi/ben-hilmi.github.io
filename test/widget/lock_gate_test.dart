import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/repositories/security_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/theme_repository_impl.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_bloc.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_event.dart';
import 'package:memoria_flutter/presentation/blocs/theme/theme_bloc.dart';
import 'package:memoria_flutter/presentation/widgets/lock_gate.dart';
import 'package:memoria_flutter/presentation/widgets/lock_screen.dart';

void main() {
  testWidgets('unknown durum özel içeriği gizler; init sonrası açılır', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final LockBloc lockBloc = LockBloc(
      repository: const NoOpSecurityRepository(),
      preferences: prefs,
    );
    final ThemeBloc themeBloc = ThemeBloc(
      repository: ThemeRepositoryImpl(
        preferences: prefs,
        rewards: InMemorySecureKeyValueStore(),
      ),
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<LockBloc>.value(value: lockBloc),
          BlocProvider<ThemeBloc>.value(value: themeBloc),
        ],
        child: const MaterialApp(
          home: LockGate(
            child: Text('özel içerik', key: Key('private_content')),
          ),
        ),
      ),
    );

    // LockAppStarted henüz işlenmedi: status unknown.
    expect(find.byKey(const Key('private_content')), findsNothing);
    expect(find.byType(LockScreen), findsOneWidget);

    lockBloc.add(const LockAppStarted());
    // Sınırlı pump'lar yeterli; pumpAndSettle gereksiz yere uzayabiliyor.
    for (int i = 0; i < 8; i++) {
      await tester.pump();
    }

    expect(find.byType(LockScreen), findsNothing);
    expect(find.byKey(const Key('private_content')), findsOneWidget);
  });
}
