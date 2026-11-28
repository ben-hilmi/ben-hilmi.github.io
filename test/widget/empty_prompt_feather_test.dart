import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/presentation/widgets/day_card_components.dart';

void main() {
  for (final ThemeTokens tokens in AppThemes.all) {
    testWidgets(
      'boş gün kartı ${tokens.id} temasında tek ikon ailesini kullanır',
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

        expect(find.byIcon(Icons.auto_stories_rounded), findsOneWidget);
        final Icon icon = tester.widget<Icon>(
          find.byIcon(Icons.auto_stories_rounded),
        );
        expect(icon.size, 88);
        expect(
          icon.color,
          tokens.id == 'blossom'
              ? tokens.navigationIcon ?? tokens.highlight
              : tokens.highlight.withValues(alpha: .82),
        );
      },
    );
  }

  testWidgets('odak yokken ikon görünmez', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EmptyPrompt(
          tokens: AppThemes.all.first,
          text: 'Bugün neyi hatırlamak istersin?',
          isFocused: false,
        ),
      ),
    );

    expect(find.byIcon(Icons.auto_stories_rounded), findsNothing);
  });
}
