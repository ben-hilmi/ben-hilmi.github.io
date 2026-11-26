import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/presentation/widgets/day_card_components.dart';
import 'package:memoria_flutter/presentation/widgets/feather_icon.dart';

void main() {
  testWidgets('tüy ikonu verilen rengi ve ölçüyü kullanır', (
    WidgetTester tester,
  ) async {
    const Color color = Color(0xFF123456);

    await tester.pumpWidget(
      const MaterialApp(home: FeatherIcon(color: color, size: 26)),
    );

    final FeatherIcon icon = tester.widget<FeatherIcon>(
      find.byType(FeatherIcon),
    );
    expect(icon.color, color);
    expect(icon.size, 26);

    final Finder featherTree = find.byType(FeatherIcon);
    final SizedBox box = tester.widget<SizedBox>(
      find.descendant(of: featherTree, matching: find.byType(SizedBox)),
    );
    expect(box.width, 26);
    expect(box.height, 26);

    final CustomPaint paint = tester.widget<CustomPaint>(
      find.descendant(of: featherTree, matching: find.byType(CustomPaint)),
    );
    expect(paint.painter, isA<FeatherPainter>());
    expect((paint.painter! as FeatherPainter).color, color);
  });

  for (final ThemeTokens tokens in AppThemes.all) {
    testWidgets(
      'boş gün kartı ${tokens.id} temasında odaktayken tüy ikonu kullanır',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: EmptyPrompt(
              tokens: tokens,
              text: 'Bugün neyi hatırlamak istersin?',
              isFocused: true,
            ),
          ),
        );

        expect(find.byType(FeatherIcon), findsOneWidget);
        expect(find.byType(Icon), findsNothing);

        final FeatherIcon icon = tester.widget<FeatherIcon>(
          find.byType(FeatherIcon),
        );
        expect(
          icon.color,
          tokens.id == 'blossom'
              ? tokens.navigationIcon ?? tokens.highlight
              : tokens.highlight.withValues(alpha: .82),
        );
        expect(icon.size, 88);
      },
    );
  }

  testWidgets('odak yokken tüy ikonu görünmez', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EmptyPrompt(
          tokens: AppThemes.all.first,
          text: 'Bugün neyi hatırlamak istersin?',
          isFocused: false,
        ),
      ),
    );

    expect(find.byType(FeatherIcon), findsNothing);
  });
}
