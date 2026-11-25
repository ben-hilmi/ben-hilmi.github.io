import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_extras.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/utils/date_utils.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_bloc.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_event.dart';
import 'package:memoria_flutter/presentation/widgets/deck_widgets.dart';
import 'package:memoria_flutter/presentation/widgets/ghost_year.dart';

import '../helpers/faz3_app.dart';

/// Hayalet gün/yıl premium katmanı (PARITY_CONTRACT §9.1).
///
/// İzole testler odometre yuvarlanmasını ve `reduceMotion` kapısını tek
/// bileşen üzerinde doğrular; uygulama testleri ay bağlamı, hafta sonu
/// vurgusu ve anı göstergesinin gerçek kart sahnesinde görünür olduğunu
/// doğrular.
void main() {
  testWidgets('gün sayısı değişince hayalet gün odometre gibi yuvarlanır', (
    WidgetTester tester,
  ) async {
    Widget tree(DateTime date) => MaterialApp(
      home: Center(
        child: GhostDayIndicator(
          date: date,
          language: 'tr',
          tokens: AppThemes.midnight,
        ),
      ),
    );

    await tester.pumpWidget(tree(DateTime(2026, 11, 21)));
    expect(find.text('21'), findsOneWidget);
    expect(find.text('22'), findsNothing);

    await tester.pumpWidget(tree(DateTime(2026, 11, 22)));
    await tester.pump();
    // Yuvarlama sırasında çıkan ve giren içerik birlikte görünür.
    expect(find.text('21'), findsOneWidget);
    expect(find.text('22'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('21'), findsNothing);
    expect(find.text('22'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('yıl değişince hayalet yıl odometre gibi yuvarlanır', (
    WidgetTester tester,
  ) async {
    Widget tree(int year) => MaterialApp(
      home: Center(
        child: GhostYear(
          year: year,
          yearSuffix: '',
          color: AppThemes.midnight.year.future,
          glow: AppThemes.midnight.year.futureGlow,
          onTap: () {},
        ),
      ),
    );

    await tester.pumpWidget(tree(2026));
    expect(find.text('2026'), findsOneWidget);

    await tester.pumpWidget(tree(2027));
    await tester.pump();
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('2027'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('2026'), findsNothing);
    expect(find.text('2027'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduceMotion açıkken hayalet gün ve yıl anında değişir', (
    WidgetTester tester,
  ) async {
    Widget dayTree(DateTime date) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Center(
          child: GhostDayIndicator(
            date: date,
            language: 'tr',
            tokens: AppThemes.midnight,
          ),
        ),
      ),
    );
    Widget yearTree(int year) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Center(
          child: GhostYear(
            year: year,
            yearSuffix: '',
            color: AppThemes.midnight.year.future,
            glow: AppThemes.midnight.year.futureGlow,
            onTap: () {},
          ),
        ),
      ),
    );

    await tester.pumpWidget(dayTree(DateTime(2026, 11, 21)));
    await tester.pumpWidget(dayTree(DateTime(2026, 11, 22)));
    await tester.pump();
    expect(find.text('21'), findsNothing);
    expect(find.text('22'), findsOneWidget);

    await tester.pumpWidget(yearTree(2026));
    await tester.pumpWidget(yearTree(2027));
    await tester.pump();
    expect(find.text('2026'), findsNothing);
    expect(find.text('2027'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ay sınırında hayalet gün ay kısaltması gösterir', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    BlocProvider.of<JournalBloc>(
      tester.element(find.byKey(const Key('deck_card_stage'))),
    ).add(const JournalDateSelected('2026-12-01'));
    await tester.pumpAndSettle();

    final Finder previous = find.byKey(const Key('deck_ghost_previous_day'));
    final GhostDayIndicator indicator = tester.widget<GhostDayIndicator>(
      previous,
    );
    expect(indicator.monthContext, isTrue);
    // 1 Aralık → sol hayalet 30 Kasım; etiket hafta günü yerine ay kısaltması.
    expect(
      find.descendant(of: previous, matching: find.text('30')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: previous, matching: find.text('KAS')),
      findsOneWidget,
    );
    // Sağ hayalet aynı ayda kaldığı için hafta günü etiketiyle kalır.
    final Finder next = find.byKey(const Key('deck_ghost_next_day'));
    expect(tester.widget<GhostDayIndicator>(next).monthContext, isFalse);
    expect(
      find.descendant(of: next, matching: find.text('ÇAR')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('hafta sonu hayalet etiketleri highlight tonuna geçer', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    BlocProvider.of<JournalBloc>(
      tester.element(find.byKey(const Key('deck_card_stage'))),
    ).add(const JournalDateSelected('2026-11-28'));
    await tester.pumpAndSettle();

    // 28 Kasım 2026 Cumartesi → sol 27 Cuma, sağ 29 Pazar.
    final Finder previous = find.byKey(const Key('deck_ghost_previous_day'));
    final Finder next = find.byKey(const Key('deck_ghost_next_day'));

    final GhostDayIndicator prevIndicator = tester.widget<GhostDayIndicator>(
      previous,
    );
    final Text cum = tester.widget<Text>(
      find.descendant(of: previous, matching: find.text('CUM')),
    );
    expect(cum.style!.color, prevIndicator.tokens.extras.ghostLabel);
    expect(prevIndicator.monthContext, isFalse);

    final GhostDayIndicator nextIndicator = tester.widget<GhostDayIndicator>(
      next,
    );
    final Text paz = tester.widget<Text>(
      find.descendant(of: next, matching: find.text('PAZ')),
    );
    expect(paz.style!.color, nextIndicator.tokens.highlight);
    expect(nextIndicator.monthContext, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('komşu günde anı varsa hayalet anı göstergesi görünür', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await bundle.journal.upsertDay(
      JournalDateUtils.key(DateTime(2026, 11, 29)),
      <JournalEntry>[
        const JournalEntry(
          id: 'ghost_memory_1',
          time: '09:00',
          text: 'Komşu gün anısı',
        ),
      ],
    );
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    BlocProvider.of<JournalBloc>(
      tester.element(find.byKey(const Key('deck_card_stage'))),
    ).add(const JournalDateSelected('2026-11-28'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('deck_ghost_next_day')),
        matching: find.byKey(const Key('deck_ghost_memory')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('deck_ghost_previous_day')),
        matching: find.byKey(const Key('deck_ghost_memory')),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
