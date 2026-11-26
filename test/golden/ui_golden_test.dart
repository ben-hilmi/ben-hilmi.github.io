import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/presentation/screens/crash_screen.dart';
import 'package:memoria_flutter/presentation/widgets/composer_bar.dart';
import 'package:memoria_flutter/presentation/widgets/day_card.dart';

import 'golden_helpers.dart';

void main() {
  testWidgets('gün kartı — boş durum golden', (WidgetTester tester) async {
    await pumpGolden(
      tester,
      SizedBox(
        key: const Key('golden_card'),
        height: 420,
        child: DayCard(
          isFocused: true,
          onCalendar: () {},
          onSearch: () {},
          onSettings: () {},
          dateKey: '2026-11-19',
          entries: const <JournalEntry>[],
          tokens: AppThemes.midnight,
          language: 'tr',
        ),
      ),
      tokens: AppThemes.midnight,
    );
    await expectLater(
      find.byKey(const Key('golden_card')),
      matchesGoldenFile('card_empty.png'),
    );
  });

  testWidgets('gün kartı — notlu durum golden', (WidgetTester tester) async {
    await pumpGolden(
      tester,
      SizedBox(
        key: const Key('golden_card'),
        height: 420,
        child: DayCard(
          isFocused: true,
          onCalendar: () {},
          onSearch: () {},
          onSettings: () {},
          dateKey: '2026-11-19',
          entries: const <JournalEntry>[
            JournalEntry(
              id: 'g1',
              time: '09:30',
              text: 'Golden test notu',
              color: 'yellow',
            ),
            JournalEntry(
              id: 'g2',
              time: '14:15',
              text: 'İkinci not',
              color: 'blue',
            ),
          ],
          tokens: AppThemes.midnight,
          language: 'tr',
        ),
      ),
      tokens: AppThemes.midnight,
    );
    await expectLater(
      find.byKey(const Key('golden_card')),
      matchesGoldenFile('card_with_entries.png'),
    );
  });

  testWidgets('composer golden', (WidgetTester tester) async {
    await pumpGolden(
      tester,
      ComposerBar(
        key: const Key('golden_composer'),
        tokens: AppThemes.midnight,
        onSubmit: (_) {},
        hint: const AppStrings('tr').composerHint,
        autoFocus: false,
      ),
      tokens: AppThemes.midnight,
    );
    await expectLater(
      find.byKey(const Key('golden_composer')),
      matchesGoldenFile('composer.png'),
    );
  });

  testWidgets('çöküş ekranı golden', (WidgetTester tester) async {
    await pumpGolden(
      tester,
      CrashScreen(
        report: goldenCrashReport(),
        language: 'tr',
        onSafeMode: () {},
      ),
    );
    await expectLater(
      find.byKey(const Key('crash_screen')),
      matchesGoldenFile('crash_screen.png'),
    );
  });
}
