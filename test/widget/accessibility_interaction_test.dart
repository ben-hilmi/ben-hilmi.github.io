import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/core/constants/theme_extras.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/utils/memoria_feedback.dart';
import 'package:memoria_flutter/presentation/widgets/ghost_year.dart';

import '../helpers/faz3_app.dart';

void main() {
  setUp(() {
    MemoriaFeedback.enabled = true;
  });

  tearDown(() {
    MemoriaFeedback.enabled = true;
  });

  testWidgets('reduceMotion açıkken tema geçiş süresi ve eğrisi sıfırlanır', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(buildFaz3App().app);
    await tester.pumpAndSettle();

    final AnimatedTheme animated = tester.widget<AnimatedTheme>(
      find.byKey(const Key('app_theme_transition')),
    );
    // AnimatedTheme, MaterialApp'in MediaQuery'sinin altında kurulduğu için
    // cihazın disableAnimations bayrağı burada görülebilmeli.
    expect(animated.duration, Duration.zero);
    expect(animated.curve, Curves.linear);
  });

  testWidgets('normal tema geçişi korunur', (WidgetTester tester) async {
    await tester.pumpWidget(buildFaz3App().app);
    await tester.pumpAndSettle();
    final AnimatedTheme animated = tester.widget<AnimatedTheme>(
      find.byKey(const Key('app_theme_transition')),
    );
    expect(animated.duration, MemoriaGeometry.themeTransition);
  });

  testWidgets('yatay kaydırma tek selection haptiği üretir', (
    WidgetTester tester,
  ) async {
    final List<MethodCall> calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(buildFaz3App().app);
    await tester.pumpAndSettle();
    calls.clear();

    await tester.fling(
      find.byKey(const Key('deck_card_stage')),
      const Offset(-300, 0),
      1200,
    );
    await tester.pumpAndSettle();

    expect(
      calls
          .where((MethodCall call) => call.method == 'HapticFeedback.vibrate')
          .length,
      1,
    );
  });

  testWidgets('yıl hayaletinin hit alanı 44dp, görsel bandı 22px', (
    WidgetTester tester,
  ) async {
    int taps = 0;
    final ThemeTokens tokens = AppThemes.midnight;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: GhostYear(
            year: 2027,
            yearSuffix: '',
            color: tokens.year.future,
            glow: tokens.year.futureGlow,
            onTap: () => taps++,
          ),
        ),
      ),
    );

    final Rect band = tester.getRect(find.byKey(const Key('ghost_year_band')));
    final Rect hit = tester.getRect(
      find.byKey(const Key('ghost_year_hit_area')),
    );
    expect(
      band.height,
      GhostYear.bandHeight(tester.element(find.byType(GhostYear))),
    );
    expect(
      hit.height,
      greaterThanOrEqualTo(MemoriaGeometry.minimumTouchTarget),
    );

    // Görsel bandın dışında kalan üst kenara dokunmak da yılı değiştirmeli.
    await tester.tapAt(hit.topCenter + const Offset(0, 3));
    expect(taps, 1);
  });
}
