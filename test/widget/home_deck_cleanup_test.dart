import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/utils/date_utils.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_bloc.dart';
import 'package:memoria_flutter/presentation/screens/home_deck.dart';

import '../helpers/faz3_app.dart';

void main() {
  testWidgets('varsayılan renk seçimi kayıtlı notun rengini temizler', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await bundle.journal.upsertDay(JournalDateUtils.todayKey(), <JournalEntry>[
      const JournalEntry(
        id: 'a',
        time: '09:00',
        text: 'Renkli not',
        color: 'yellow',
      ),
    ]);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('entry-options-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('entry_color_default')));
    await tester.pumpAndSettle();

    final List<JournalEntry> saved =
        (await bundle.journal.snapshot())[JournalDateUtils.todayKey()] ??
        <JournalEntry>[];
    expect(saved.single.color, isNull);
  });

  testWidgets('rastgele anı vurgusu süresi dolunca kalkar', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    final String yesterday = JournalDateUtils.key(
      JournalDateUtils.addDays(DateTime.now(), -1),
    );
    await bundle.journal.upsertDay(yesterday, <JournalEntry>[
      const JournalEntry(id: 'random_1', time: '09:00', text: 'Rastgele anı'),
    ]);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('composer_dice')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('memory_highlighted_entry')), findsOneWidget);

    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('memory_highlighted_entry')), findsNothing);
  });

  testWidgets('bugüne dön düğmesi seçili tarihi geri getirir', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();
    final JournalBloc bloc = BlocProvider.of<JournalBloc>(
      tester.element(find.byType(HomeDeck)),
    );

    await tester.tap(find.byKey(const Key('deck_next_year')));
    await tester.pumpAndSettle();
    expect(bloc.state.selectedDateKey, isNot(JournalDateUtils.todayKey()));
    expect(find.byKey(const Key('morph_fab_today')), findsOneWidget);

    // FAB animasyon katmanlarının üstünde olduğu için callback'i doğrudan
    // tetikliyoruz; davranış dalı (_jumpToToday) bu yolla kapsanır.
    tester.widget<InkWell>(find.byKey(const Key('morph_fab_today'))).onTap!();
    await tester.pumpAndSettle();

    expect(bloc.state.selectedDateKey, JournalDateUtils.todayKey());
    expect(find.byKey(const Key('morph_fab_today')), findsNothing);
  });

  testWidgets('taslak varken yıl değişimi engellenir ve bilgi gösterilir', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();
    final JournalBloc bloc = BlocProvider.of<JournalBloc>(
      tester.element(find.byType(HomeDeck)),
    );

    await tester.enterText(find.byKey(const Key('composer_input')), 'Taslak');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('deck_next_year')));
    await tester.pumpAndSettle();

    expect(bloc.state.selectedDateKey, JournalDateUtils.todayKey());
    expect(
      find.text('Başka güne geçmeden önce notunu kaydet veya temizle.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 3));
  });
}
