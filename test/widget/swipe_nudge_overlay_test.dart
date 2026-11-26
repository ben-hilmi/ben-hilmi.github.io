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

  testWidgets(
    'her açıklama kendi kaydırma yönünde, kartın içinde durur',
    (WidgetTester tester) async {
      Future<Offset> centerAt(double progress, String name) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 380,
                  height: 420,
                  child: SwipeNudgeOverlay(
                    progress: progress,
                    tokens: AppThemes.light,
                    language: 'tr',
                  ),
                ),
              ),
            ),
          ),
        );
        return tester.getCenter(find.byKey(Key('swipe_nudge_caption_$name')));
      }

      const Key handKey = Key('swipe_nudge_hand');
      // İlk pump hem kart hem el konumunu oluşturur.
      await centerAt(.12, 'right');
      final Rect card = tester.getRect(find.byType(SwipeNudgeOverlay));
      final Offset hand = tester.getCenter(find.byKey(handKey));

      final Offset right = await centerAt(.12, 'right');
      expect(right.dx, greaterThan(hand.dx + 40));
      expect((right.dy - hand.dy).abs(), lessThan(2));
      expect(tester.getBottomRight(find.byKey(const Key('swipe_nudge_caption_right'))).dx,
          lessThan(card.right));

      final Offset left = await centerAt(.35, 'left');
      expect(left.dx, lessThan(hand.dx - 40));
      expect((left.dy - hand.dy).abs(), lessThan(2));
      expect(tester.getTopLeft(find.byKey(const Key('swipe_nudge_caption_left'))).dx,
          greaterThan(card.left));

      final Offset up = await centerAt(.60, 'up');
      expect(up.dy, lessThan(hand.dy - 40));
      expect((up.dx - hand.dx).abs(), lessThan(2));
      expect(tester.getTopLeft(find.byKey(const Key('swipe_nudge_caption_up'))).dy,
          greaterThan(card.top));

      final Offset down = await centerAt(.82, 'down');
      expect(down.dy, greaterThan(hand.dy + 40));
      expect((down.dx - hand.dx).abs(), lessThan(2));
      expect(tester.getBottomLeft(find.byKey(const Key('swipe_nudge_caption_down'))).dy,
          lessThan(card.bottom));
    },
  );
}
