import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/error/global_error_handler.dart';
import 'package:memoria_flutter/core/error/safe_mode.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/main.dart' as app_main;

import '../helpers/faz3_app.dart';

void main() {
  testWidgets('dil değişimi tüm uygulamaya yayılır ve kalıcıdır', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    expect(find.text(const AppStrings('tr').composerHint), findsOneWidget);

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('settings_language_selector')),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_language_selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('language_en')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_close')));
    await tester.pumpAndSettle();

    expect(find.text(const AppStrings('en').composerHint), findsOneWidget);
    expect(await bundle.preferences.read(AppConstants.prefLanguage), 'en');
  });

  testWidgets('çöküşte Güvenli Mod veriyi koruyup uygulamaya döner', (
    WidgetTester tester,
  ) async {
    final CrashReporter reporter = CrashReporter();
    final Faz3AppBundle bundle = buildFaz3App(crashReporter: reporter);
    const String dateKey = '2026-11-19';
    await bundle.journal.upsertDay(dateKey, const <JournalEntry>[
      JournalEntry(id: 'a', time: '09:00', text: 'Güvenli mod notu'),
    ]);
    await bundle.theme.select('light');

    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    reporter.reportError(StateError('test crash'), null);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('crash_screen')), findsOneWidget);
    expect(find.text(const AppStrings('tr').crashTitle), findsOneWidget);

    await tester.tap(find.byKey(const Key('crash_safe_mode')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('crash_screen')), findsNothing);
    expect(reporter.hasCrash, isFalse);
    expect(
      (await bundle.journal.snapshot())[dateKey]!.single.text,
      'Güvenli mod notu',
    );
    expect(bundle.theme.current.id, AppConstants.defaultThemeId);
  });

  testWidgets(
    'bozuk pref -> startup fallback safe mode -> tercih temizlenir ve kurtarılır',
    (WidgetTester tester) async {
      final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
      await prefs.write(AppConstants.prefTheme, 'corrupted_theme');
      await prefs.write(AppConstants.prefMigratedV3, 'true');

      final CrashReporter reporter = CrashReporter();
      final CrashReport report = CrashReport(
        message: 'StateError: startup crash',
        stack: '',
        timestamp: DateTime(2026, 11, 24),
      );
      reporter.reportError(StateError('startup crash'), null);
      bool recovered = false;

      await tester.pumpWidget(
        app_main.buildFallbackCrashScreen(
          report: report,
          reporter: reporter,
          safeModeFactory: () async => SafeModeService(prefs),
          onRecovered: () => recovered = true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('crash_screen')), findsOneWidget);
      expect(find.byKey(const Key('crash_back')), findsOneWidget);

      await tester.tap(find.byKey(const Key('crash_safe_mode')));
      await tester.pumpAndSettle();

      expect(await prefs.read(AppConstants.prefTheme), isNull);
      expect(await prefs.read(AppConstants.prefMigratedV3), 'true');
      expect(reporter.hasCrash, isFalse);
      expect(recovered, isTrue);
    },
  );

  testWidgets(
    'startup fallback safe mode reset hatasında bile raporu temizler',
    (WidgetTester tester) async {
      final CrashReporter reporter = CrashReporter();
      final CrashReport report = CrashReport(
        message: 'StateError: startup crash',
        stack: '',
        timestamp: DateTime(2026, 11, 24),
      );
      reporter.reportError(StateError('startup crash'), null);
      bool recovered = false;

      await tester.pumpWidget(
        app_main.buildFallbackCrashScreen(
          report: report,
          reporter: reporter,
          safeModeFactory: () async => throw StateError('prefs unavailable'),
          onRecovered: () => recovered = true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('crash_safe_mode')));
      await tester.pumpAndSettle();

      expect(reporter.hasCrash, isFalse);
      expect(recovered, isTrue);
    },
  );
}
