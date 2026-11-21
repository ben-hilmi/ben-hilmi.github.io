import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';

import '../helpers/faz3_app.dart';

/// Vite `OnboardingModal.jsx` + `useOnboardingFlow.js` davranış testleri.
void main() {
  const AppStrings tr = AppStrings('tr');

  /// Telefon benzeri viewport: rehber kartı sığar, kaydırma gerekmez.
  Future<void> pumpApp(WidgetTester tester, Faz3AppBundle bundle) async {
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();
  }

  Future<void> tapNext(WidgetTester tester) async {
    final Finder next = find.byKey(const Key('onboarding_next'));
    await tester.ensureVisible(next);
    await tester.pumpAndSettle();
    await tester.tap(next);
    await tester.pumpAndSettle();
  }

  testWidgets('ilk açılışta rehber gösterilir, atlama anahtarları yazar', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App(onboardingDone: false);
    await pumpApp(tester, bundle);

    expect(find.byKey(const Key('onboarding_skip')), findsOneWidget);
    expect(find.text(tr.onboardingStep(1, 4)), findsOneWidget);

    final int before = DateTime.now().millisecondsSinceEpoch;
    await tester.tap(find.byKey(const Key('onboarding_skip')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('onboarding_skip')), findsNothing);
    expect(await bundle.preferences.read(AppConstants.prefOnboardedV8), 'true');
    final String? hint = await bundle.preferences.read(
      AppConstants.prefDayHintUntil,
    );
    expect(hint, isNotNull);
    expect(int.parse(hint!), greaterThan(before));
  });

  testWidgets('ileri/geri slaytlar arasında gezinir', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App(onboardingDone: false);
    await pumpApp(tester, bundle);

    expect(find.text(tr.onboardingStep(1, 4)), findsOneWidget);
    expect(find.byKey(const Key('onboarding_back')), findsNothing);

    for (int i = 0; i < 3; i++) {
      await tapNext(tester);
    }

    expect(find.text(tr.onboardingStep(4, 4)), findsOneWidget);
    expect(find.byKey(const Key('onboarding_back')), findsOneWidget);
    expect(find.text(tr.onboardingSlide4Action), findsOneWidget);

    await tester.tap(find.byKey(const Key('onboarding_back')));
    await tester.pumpAndSettle();
    expect(find.text(tr.onboardingStep(3, 4)), findsOneWidget);
  });

  testWidgets('son slaytta ilham çipi composer ı doldurur', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App(onboardingDone: false);
    await pumpApp(tester, bundle);

    for (int i = 0; i < 3; i++) {
      await tapNext(tester);
    }

    await tester.tap(
      find.byKey(Key('onboarding_chip_${tr.onboardingPromptJobLabel}')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('onboarding_skip')), findsNothing);
    final String jobText = tr.onboardingPrompts
        .firstWhere((p) => p.label == tr.onboardingPromptJobLabel)
        .text;
    final TextField input = tester.widget<TextField>(
      find.byKey(const Key('composer_input')),
    );
    expect(input.controller!.text, jobText);
  });

  testWidgets('ayarlardan rehber yeniden açılır ve ipucu anahtarını yazmaz', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await pumpApp(tester, bundle);

    // Rehber otomatik açılmamalı (zaten tamamlandı).
    expect(find.byKey(const Key('onboarding_skip')), findsNothing);

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('settings_open_guide')),
      300,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('settings_scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_open_guide')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('onboarding_skip')), findsOneWidget);

    for (int i = 0; i < 3; i++) {
      await tapNext(tester);
    }
    // Yeniden açılışta son slayt düğmesi "Dön" olur.
    expect(find.text(tr.onboardingReturn), findsOneWidget);

    await tester.tap(find.byKey(const Key('onboarding_skip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('onboarding_skip')), findsNothing);
  });
}
