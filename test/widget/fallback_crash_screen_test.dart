import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/error/global_error_handler.dart';
import 'package:memoria_flutter/core/error/safe_mode.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/main.dart' as app_main;

CrashReporter _reportedReporter({String language = 'tr'}) {
  final CrashReporter reporter = CrashReporter(language: language);
  reporter.reportError(StateError('startup crash'), null);
  return reporter;
}

CrashReport get _report => CrashReport(
  message: 'StateError: startup crash',
  stack: '',
  timestamp: DateTime(2026, 11, 24),
);

void main() {
  testWidgets('varsayılan geri dönüş çöküş raporunu temizler', (
    WidgetTester tester,
  ) async {
    final CrashReporter reporter = _reportedReporter();

    await tester.pumpWidget(
      app_main.buildFallbackCrashScreen(report: _report, reporter: reporter),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('crash_screen')), findsOneWidget);
    await tester.tap(find.byKey(const Key('crash_back')));
    await tester.pumpAndSettle();

    expect(reporter.hasCrash, isFalse);
  });

  testWidgets('özel geri çağrı verildiğinde rapor korunur', (
    WidgetTester tester,
  ) async {
    final CrashReporter reporter = _reportedReporter();
    bool backCalled = false;

    await tester.pumpWidget(
      app_main.buildFallbackCrashScreen(
        report: _report,
        reporter: reporter,
        onBack: () => backCalled = true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('crash_back')));
    await tester.pumpAndSettle();

    expect(backCalled, isTrue);
    expect(reporter.hasCrash, isTrue);
  });

  testWidgets('güvenli mod çift dokunuşta yalnızca bir kez tetiklenir', (
    WidgetTester tester,
  ) async {
    final CrashReporter reporter = _reportedReporter();
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final Completer<SafeModeService> pending = Completer<SafeModeService>();
    int recovered = 0;

    await tester.pumpWidget(
      app_main.buildFallbackCrashScreen(
        report: _report,
        reporter: reporter,
        safeModeFactory: () => pending.future,
        onRecovered: () => recovered++,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('crash_safe_mode')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('crash_safe_mode')));
    await tester.pump();

    pending.complete(SafeModeService(prefs));
    await tester.pumpAndSettle();

    expect(recovered, 1);
    expect(reporter.hasCrash, isFalse);
  });

  testWidgets('hata ekranı reporter dilini kullanır', (
    WidgetTester tester,
  ) async {
    final CrashReporter reporter = _reportedReporter(language: 'en');

    await tester.pumpWidget(
      app_main.buildFallbackCrashScreen(report: _report, reporter: reporter),
    );
    await tester.pumpAndSettle();

    expect(find.text(const AppStrings('en').crashTitle), findsOneWidget);
  });
}
