import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/presentation/widgets/swipe_nudge_overlay.dart';

void main() {
  testWidgets(
    'el hareketi ve Türkçe açıklamalar yalnızca ilgili pencerede görünür',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox.expand(
              child: FittedBox(
                child: SizedBox(
                  width: 380,
                  height: 420,
                  child: Stack(
                    children: <Widget>[
                      SwipeNudgeOverlay(
                        progress: .12,
                        tokens: AppThemes.light,
                        language: 'tr',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('swipe_nudge_hand')), findsOneWidget);
      expect(find.text('Önceki gün'), findsOneWidget);
      final Opacity captionOpacity = tester.widget<Opacity>(
        find.ancestor(
          of: find.byKey(const Key('swipe_nudge_caption_right')),
          matching: find.byType(Opacity),
        ),
      );
      expect(captionOpacity.opacity, greaterThan(0));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox.expand(
              child: FittedBox(
                child: SizedBox(
                  width: 380,
                  height: 420,
                  child: Stack(
                    children: <Widget>[
                      SwipeNudgeOverlay(
                        progress: .5,
                        tokens: AppThemes.light,
                        language: 'en',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Next day'), findsOneWidget);
      final Opacity hiddenCaption = tester.widget<Opacity>(
        find.ancestor(
          of: find.byKey(const Key('swipe_nudge_caption_left')),
          matching: find.byType(Opacity),
        ),
      );
      expect(hiddenCaption.opacity, 0);
    },
  );
}
