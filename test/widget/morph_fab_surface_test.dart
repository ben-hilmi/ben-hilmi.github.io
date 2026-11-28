import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/presentation/widgets/deck_widgets.dart';

void main() {
  for (final ThemeTokens tokens in AppThemes.all) {
    testWidgets(
      'bugüne dön FAB ${tokens.id} temasında dolgusuz, ikon rengi korunur',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: MorphFab(
              tokens: tokens,
              label: 'Bugüne Dön',
              todayWord: 'BUGÜN',
              returnWord: 'DÖN',
              dateKey: '2000-01-01',
              onTap: () {},
            ),
          ),
        );

        final Material surface = tester.widget<Material>(
          find.byType(Material).first,
        );
        expect(surface.color, Colors.transparent);

        final Container container = tester.widget<Container>(
          find.descendant(
            of: find.byType(Material),
            matching: find.byType(Container),
          ),
        );
        final BoxDecoration decoration = container.decoration! as BoxDecoration;
        expect(decoration.color, isNull);
        expect(decoration.boxShadow, isNull);
        expect(decoration.border?.top.color, tokens.accentBorder);

        final List<Text> labels = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byType(Material),
                matching: find.byType(Text),
              ),
            )
            .toList();
        expect(labels.map((Text label) => label.style?.color), <Color?>[
          tokens.foreground,
          tokens.secondaryText,
        ]);

        final Icon icon = tester.widget<Icon>(
          find.descendant(
            of: find.byType(Material),
            matching: find.byType(Icon),
          ),
        );
        expect(icon.color, tokens.foreground);
      },
    );
  }
}
