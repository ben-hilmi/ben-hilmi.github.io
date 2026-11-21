import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/presentation/widgets/day_swipe_hint.dart';

import '../helpers/faz3_app.dart';

/// Vite `JournalDayStage` + `useOnboardingFlow` kaydırma ipucu testleri.
void main() {
  const DaySwipeHintCopy trCopy = DaySwipeHintCopy(
    swipe: 'için kaydır',
    next: 'Sonraki gün',
    previous: 'Önceki gün',
    nextLabel: 'Sonraki gün için sola kaydır',
    previousLabel: 'Önceki gün için sağa kaydır',
  );

  Future<void> pumpWithHint(
    WidgetTester tester, {
    required String until,
  }) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await bundle.preferences.write(AppConstants.prefDayHintUntil, until);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();
  }

  testWidgets('7 dil metinleri Vite daySwipeHintCopy ile birebir', (
    WidgetTester tester,
  ) async {
    expect(
      DaySwipeHintCopy.forLanguage('tr').previousLabel,
      'Önceki gün için sağa kaydır',
    );
    expect(
      DaySwipeHintCopy.forLanguage('en').nextLabel,
      'Swipe left for the next day',
    );
    expect(DaySwipeHintCopy.forLanguage('de').swipe, 'Wischen');
    expect(DaySwipeHintCopy.forLanguage('ja').next, '翌日');
    expect(DaySwipeHintCopy.forLanguage('ko').swipe, '밀어서 보기');
    expect(DaySwipeHintCopy.forLanguage('zh').previous, '上一天');
    expect(DaySwipeHintCopy.forLanguage('pt').swipe, 'Deslize');
    // Bölge kodları AppLocale.canonical ile çözülür; bilinmeyen kod tr'ye düşer.
    expect(
      DaySwipeHintCopy.forLanguage('en-US').nextLabel,
      DaySwipeHintCopy.forLanguage('en').nextLabel,
    );
    expect(DaySwipeHintCopy.forLanguage('xx-YY').previous, trCopy.previous);
    expect(MemoriaGeometry.dayHintPulse, const Duration(milliseconds: 2600));
  });

  testWidgets(
    'paylaşılan nefes animasyonu kareler arasında yeniden kullanılır',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: <Widget>[
                const Positioned.fill(child: SizedBox.expand()),
                DaySwipeHint(tokens: AppThemes.midnight, language: 'tr'),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final Finder builders = find.descendant(
        of: find.byType(DaySwipeHint),
        matching: find.byType(AnimatedBuilder),
      );
      expect(builders, findsNWidgets(2));
      final List<Listenable> first = <Listenable>[
        for (final Element element in tester.elementList(builders))
          (element.widget as AnimatedBuilder).listenable,
      ];
      await tester.pump(const Duration(milliseconds: 120));
      final List<Listenable> second = <Listenable>[
        for (final Element element in tester.elementList(builders))
          (element.widget as AnimatedBuilder).listenable,
      ];
      for (int i = 0; i < 2; i++) {
        expect(identical(first[i], second[i]), isTrue);
      }
    },
  );

  testWidgets('ipucu süresi dolmamışsa gösterilir', (
    WidgetTester tester,
  ) async {
    await pumpWithHint(
      tester,
      until: (DateTime.now().millisecondsSinceEpoch + 3600000).toString(),
    );

    expect(find.byKey(const Key('day_swipe_hint')), findsOneWidget);
    expect(find.text(trCopy.previous), findsOneWidget);
    expect(find.text(trCopy.next), findsOneWidget);
    expect(find.text(trCopy.swipe), findsNothing);
  });

  testWidgets('yatay kaydırma ipucu kalıcı olarak kapatır', (
    WidgetTester tester,
  ) async {
    await pumpWithHint(
      tester,
      until: (DateTime.now().millisecondsSinceEpoch + 3600000).toString(),
    );
    expect(find.byKey(const Key('day_swipe_hint')), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('deck_card_stage')),
      const Offset(-80, 0),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('day_swipe_hint')), findsNothing);
  });

  testWidgets('süresi dolmuş ipucu gösterilmez', (WidgetTester tester) async {
    await pumpWithHint(
      tester,
      until: (DateTime.now().millisecondsSinceEpoch - 1000).toString(),
    );

    expect(find.byKey(const Key('day_swipe_hint')), findsNothing);
  });

  testWidgets('tek ok 24px, metinler 4px boşlukla simetrik yerleşir', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: <Widget>[
              const Positioned.fill(child: SizedBox.expand()),
              DaySwipeHint(tokens: AppThemes.midnight, language: 'tr'),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final Rect previousArrows = tester.getRect(
      find.byKey(const Key('day_swipe_hint_previous_arrows')),
    );
    final Rect nextArrows = tester.getRect(
      find.byKey(const Key('day_swipe_hint_next_arrows')),
    );
    final Rect previousText = tester.getRect(
      find.byKey(const Key('day_swipe_hint_previous_text')),
    );
    final Rect nextText = tester.getRect(
      find.byKey(const Key('day_swipe_hint_next_text')),
    );

    expect(
      previousArrows.width,
      closeTo(MemoriaGeometry.dayHintArrowClusterWidth, 1),
    );
    expect(
      nextArrows.width,
      closeTo(MemoriaGeometry.dayHintArrowClusterWidth, 1),
    );
    expect(
      previousText.left - previousArrows.right,
      closeTo(MemoriaGeometry.dayHintDirectionGap, 1),
    );
    expect(
      nextArrows.left - nextText.right,
      closeTo(MemoriaGeometry.dayHintDirectionGap, 1),
    );
    expect(previousText.top, closeTo(nextText.top, 1));
    expect(previousArrows.left, lessThan(previousText.left));
    expect(nextText.left, lessThan(nextArrows.left));
  });
}
