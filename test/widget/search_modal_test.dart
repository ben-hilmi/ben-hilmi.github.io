import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/presentation/modals/search_modal.dart';

/// Vite `SearchModal.jsx` Türkçe normalizasyon / vurgu testleri.
void main() {
  const AppStrings strings = AppStrings('tr');

  Future<void> pumpModal(
    WidgetTester tester, {
    required JournalEntries entries,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SearchModal(
            entries: entries,
            tokens: AppThemes.midnight,
            strings: strings,
            language: 'tr',
            onSelectedDate: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('arama temizlenince sonuçlar kalkar ve odak korunur', (
    WidgetTester tester,
  ) async {
    await pumpModal(
      tester,
      entries: <String, List<JournalEntry>>{
        '2026-11-20': <JournalEntry>[
          const JournalEntry(id: 'a', time: '09:00', text: 'Deneme anısı'),
        ],
      },
    );
    final Finder input = find.byKey(const Key('search_input'));
    final Finder clear = find.byKey(const Key('search_clear'));
    expect(clear, findsNothing);
    await tester.enterText(input, 'Deneme');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('search_result_2026-11-20')), findsOneWidget);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    final TextField field = tester.widget<TextField>(input);
    expect(field.controller!.text, isEmpty);
    expect(field.focusNode!.hasFocus, isTrue);
    expect(clear, findsNothing);
    expect(find.byKey(const Key('search_result_2026-11-20')), findsNothing);
  });

  testWidgets('tek karakterli İ araması vurguda aralık hatası vermez', (
    WidgetTester tester,
  ) async {
    await pumpModal(
      tester,
      entries: <String, List<JournalEntry>>{
        '2026-11-20': <JournalEntry>[
          const JournalEntry(id: 'a', time: '09:00', text: 'İ'),
        ],
      },
    );

    await tester.enterText(find.byKey(const Key('search_input')), 'İ');
    await tester.pump();

    expect(find.byKey(const Key('search_result_2026-11-20')), findsOneWidget);
    final RichText rich = tester.widget<RichText>(
      find.descendant(
        of: find.byKey(const Key('search_result_2026-11-20')),
        matching: find.byWidgetPredicate(
          (Widget widget) => widget is RichText && widget.maxLines == 3,
        ),
      ),
    );
    final TextSpan span = rich.text as TextSpan;
    expect(span.children, isNotNull);
    expect(span.children!.last.toPlainText(), 'İ');
  });

  testWidgets('normalizasyon sonuç kümesini ve vurguyu değiştirmez', (
    WidgetTester tester,
  ) async {
    await pumpModal(
      tester,
      entries: <String, List<JournalEntry>>{
        '2026-11-20': <JournalEntry>[
          const JournalEntry(id: 'a', time: '09:00', text: 'İstanbul güzel'),
        ],
        '2026-11-19': <JournalEntry>[
          const JournalEntry(
            id: 'b',
            time: '10:00',
            text: 'Berlin',
            mood: 'Şehir',
          ),
        ],
      },
    );

    await tester.enterText(find.byKey(const Key('search_input')), 'istanbul');
    await tester.pump();
    expect(find.byKey(const Key('search_result_2026-11-20')), findsOneWidget);
    expect(find.byKey(const Key('search_result_2026-11-19')), findsNothing);

    final RichText rich = tester.widget<RichText>(
      find.descendant(
        of: find.byKey(const Key('search_result_2026-11-20')),
        matching: find.byWidgetPredicate(
          (Widget widget) => widget is RichText && widget.maxLines == 3,
        ),
      ),
    );
    final TextSpan span = rich.text as TextSpan;
    expect(
      span.children!.any(
        (InlineSpan child) => child.toPlainText() == 'İstanbul',
      ),
      isTrue,
    );

    // Ruh hali de normalize edilmiş indexten aranır.
    await tester.enterText(find.byKey(const Key('search_input')), 'sehir');
    await tester.pump();
    expect(find.byKey(const Key('search_result_2026-11-19')), findsOneWidget);
    expect(find.byKey(const Key('search_result_2026-11-20')), findsNothing);
  });
}
