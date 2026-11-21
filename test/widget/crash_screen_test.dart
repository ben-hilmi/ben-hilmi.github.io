import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/error/global_error_handler.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/presentation/screens/crash_screen.dart';

Widget buildCrash({
  required String language,
  required VoidCallback onSafeMode,
  VoidCallback? onBack,
}) {
  return MaterialApp(
    home: CrashScreen(
      report: CrashReport(
        message: 'StateError: test',
        stack: 'at test.dart:1',
        timestamp: DateTime(2026, 11, 19),
      ),
      language: language,
      onSafeMode: onSafeMode,
      onBack: onBack,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          return null;
        });
  });

  testWidgets('çöküş ekranı 7 dilde doğru başlık ve düğmeleri gösterir', (
    WidgetTester tester,
  ) async {
    for (final String code in AppConstants.supportedLanguages) {
      final AppStrings s = AppStrings(code);
      await tester.pumpWidget(buildCrash(language: code, onSafeMode: () {}));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('crash_screen')), findsOneWidget);
      expect(find.text(s.crashTitle), findsOneWidget);
      expect(find.text(s.copyDetails), findsWidgets);
      expect(find.text(s.startSafeMode), findsOneWidget);
      expect(find.text('StateError: test'), findsOneWidget);
    }
  });

  testWidgets('hata detayı kopyalanınca onay gösterilir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildCrash(language: 'en', onSafeMode: () {}));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('crash_copy')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('crash_copied')), findsOneWidget);
    expect(find.text(const AppStrings('en').copied), findsOneWidget);
  });

  testWidgets('Güvenli Mod ve geri dönüş geri çağrıları çalışır', (
    WidgetTester tester,
  ) async {
    bool safeModeCalled = false;
    bool backCalled = false;
    await tester.pumpWidget(
      buildCrash(
        language: 'tr',
        onSafeMode: () => safeModeCalled = true,
        onBack: () => backCalled = true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('crash_safe_mode')));
    await tester.pumpAndSettle();
    expect(safeModeCalled, isTrue);

    await tester.tap(find.byKey(const Key('crash_back')));
    await tester.pumpAndSettle();
    expect(backCalled, isTrue);
  });
}
