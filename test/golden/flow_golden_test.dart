// P4 — tam ekran akış goldens: 6 tema × 4 kritik ekran.
// Bileşen goldens'inden farkı, gerçek sayfa kabuğunun (Scaffold/route,
// provider'lar, PIN tuş takımı) piksel düzeyinde kapsanmasıdır. Zaman ve dil
// sabittir; yalnızca kasıtlı UI değişiklikleri `-update-goldens` ile yazılır.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/utils/presentation_preferences.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/repositories/iap_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/security_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/theme_repository_impl.dart';
import 'package:memoria_flutter/domain/repositories/ad_repository.dart';
import 'package:memoria_flutter/domain/repositories/iap_repository.dart';
import 'package:memoria_flutter/domain/repositories/journal_repository.dart';
import 'package:memoria_flutter/domain/repositories/security_repository.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_bloc.dart';
import 'package:memoria_flutter/presentation/blocs/theme/theme_bloc.dart';
import 'package:memoria_flutter/presentation/screens/crash_screen.dart';
import 'package:memoria_flutter/presentation/screens/settings/settings_page.dart';
import 'package:memoria_flutter/presentation/widgets/lock_screen.dart';

import '../helpers/fake_ad_repository.dart';
import '../helpers/in_memory_day_store.dart';
import 'golden_helpers.dart';

Widget _lockFlow(WidgetTester tester, ThemeTokens tokens) {
  final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
  final LockBloc lockBloc = LockBloc(
    repository: const NoOpSecurityRepository(),
    preferences: prefs,
  );
  addTearDown(lockBloc.close);
  return BlocProvider<LockBloc>.value(
    value: lockBloc,
    child: SizedBox.expand(
      key: const Key('flow_lock'),
      child: LockScreen(tokens: tokens, language: 'tr'),
    ),
  );
}

Widget _settingsFlow(WidgetTester tester, ThemeTokens tokens) {
  final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
  final ThemeBloc themeBloc = ThemeBloc(
    repository: ThemeRepositoryImpl(
      preferences: prefs,
      rewards: InMemorySecureKeyValueStore(),
    ),
  );
  final LockBloc lockBloc = LockBloc(
    repository: const NoOpSecurityRepository(),
    preferences: prefs,
  );
  addTearDown(themeBloc.close);
  addTearDown(lockBloc.close);
  PresentationPreferences.themePreview.value = tokens;
  addTearDown(() => PresentationPreferences.themePreview.value = null);
  return MultiRepositoryProvider(
    providers: <RepositoryProvider<dynamic>>[
      RepositoryProvider<PreferencesStore>.value(value: prefs),
      RepositoryProvider<JournalRepository>.value(
        value: JournalRepositoryImpl(
          dayStore: InMemoryDayStore(),
          keyManager: KeyManager(InMemoryKeyStore()),
        ),
      ),
      RepositoryProvider<SecurityRepository>.value(
        value: const NoOpSecurityRepository(),
      ),
      RepositoryProvider<IapRepository>.value(value: FakeIapRepository()),
      RepositoryProvider<AdRepository>.value(value: FakeAdRepository()),
    ],
    child: BlocProvider<ThemeBloc>.value(
      value: themeBloc,
      child: BlocProvider<LockBloc>.value(
        value: lockBloc,
        child: const SettingsPage(currentLanguage: 'tr'),
      ),
    ),
  );
}

void main() {
  testWidgets('6 tema × 4 tam ekran akışı golden', (WidgetTester tester) async {
    expect(AppThemes.all, hasLength(6));

    for (final ThemeTokens tokens in AppThemes.all) {
      await pumpGolden(tester, fullScreenJournalFlow(tokens), tokens: tokens);
      await expectLater(
        find.byKey(const Key('flow_journal')),
        matchesGoldenFile('flow_${tokens.id}_journal.png'),
      );

      await pumpGolden(tester, _lockFlow(tester, tokens), tokens: tokens);
      await expectLater(
        find.byKey(const Key('flow_lock')),
        matchesGoldenFile('flow_${tokens.id}_lock.png'),
      );

      await pumpGolden(tester, _settingsFlow(tester, tokens), tokens: tokens);
      await expectLater(
        find.byKey(const Key('settings_page_scaffold')),
        matchesGoldenFile('flow_${tokens.id}_settings.png'),
      );

      await pumpGolden(
        tester,
        CrashScreen(
          report: goldenCrashReport(),
          language: 'tr',
          onSafeMode: () {},
        ),
        tokens: tokens,
      );
      await expectLater(
        find.byKey(const Key('crash_screen')),
        matchesGoldenFile('flow_${tokens.id}_crash.png'),
      );
    }
  });
}
