import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/presentation/widgets/day_entry_menu.dart';

/// Not menüsünün klavye/erişilebilirlik kabuğu testi.
void main() {
  testWidgets('menü route semantiği taşır ve Escape ile kapanır', (
    WidgetTester tester,
  ) async {
    const AppStrings strings = AppStrings('tr');
    final SemanticsHandle handle = tester.ensureSemantics();
    int edits = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (BuildContext context) => ElevatedButton(
                key: const Key('open_entry_menu'),
                onPressed: () {
                  final RenderBox box =
                      context.findRenderObject()! as RenderBox;
                  final Offset topLeft = box.localToGlobal(Offset.zero);
                  showDayEntryMenu(
                    context: context,
                    tokens: AppThemes.midnight,
                    strings: strings,
                    entry: const JournalEntry(
                      id: 'a',
                      time: '09:30',
                      text: 'Not',
                    ),
                    buttonRect: Rect.fromLTWH(
                      topLeft.dx,
                      topLeft.dy,
                      box.size.width,
                      box.size.height,
                    ),
                    onColorSelected: (_) {},
                    onEdit: () => edits++,
                    onCopy: () {},
                    onDelete: () {},
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('open_entry_menu')));
    await tester.pump();

    expect(find.byKey(const Key('entry_menu_edit')), findsOneWidget);
    final Semantics menuSemantics = tester.widget<Semantics>(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is Semantics &&
            widget.properties.label == '${strings.cardColor} · ${strings.edit}',
      ),
    );
    expect(menuSemantics.properties.namesRoute, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(find.byKey(const Key('entry_menu_edit')), findsNothing);
    expect(edits, 0);
    handle.dispose();
  });
}
