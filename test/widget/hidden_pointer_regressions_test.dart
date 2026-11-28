import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/utils/date_utils.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_bloc.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_event.dart';

import '../helpers/faz3_app.dart';

/// `_onPointerDown` / kontrol dışlaması / besteci odağı regression'ları.
void main() {
  testWidgets('besteci açılışta odaklanır', (WidgetTester tester) async {
    await tester.pumpWidget(buildFaz3App().app);
    await tester.pumpAndSettle();

    final TextField field = tester.widget<TextField>(
      find.byKey(const Key('composer_input')),
    );
    expect(field.autofocus, isTrue);
    expect(field.focusNode!.hasFocus, isTrue);
  });

  testWidgets('besteci odaklıyken tek kaydırma tarihi değiştirir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildFaz3App().app);
    await tester.pumpAndSettle();

    final Finder stage = find.byKey(const Key('deck_card_stage'));
    final JournalBloc bloc = tester.element(stage).read<JournalBloc>();
    await tester.tap(find.byKey(const Key('composer_input')));
    await tester.pumpAndSettle();
    final String before = bloc.state.selectedDateKey;

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(stage),
    );
    await gesture.moveBy(const Offset(-90, 0));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(bloc.state.selectedDateKey, isNot(before));
  });

  testWidgets('FAB üzerinden başlayan sürükleme tarihi değiştirmez', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildFaz3App().app);
    await tester.pumpAndSettle();

    final Finder stage = find.byKey(const Key('deck_card_stage'));
    final JournalBloc bloc = tester.element(stage).read<JournalBloc>();
    bloc.add(const JournalDateSelected('2000-11-22'));
    await tester.pumpAndSettle();

    const String expected = '2000-11-22';
    expect(bloc.state.selectedDateKey, expected);
    final Finder fab = find.byKey(const Key('morph_fab_today'));
    expect(fab, findsOneWidget);

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(fab),
    );
    await gesture.moveBy(const Offset(-60, 0));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(bloc.state.selectedDateKey, expected);
  });

  testWidgets('dokunmatik metin seçimi kaydırma tetiklemez', (
    WidgetTester tester,
  ) async {
    const String entryText = 'Seçim testi notu';
    final Faz3AppBundle bundle = buildFaz3App();
    await bundle.journal.upsertDay(JournalDateUtils.todayKey(), <JournalEntry>[
      const JournalEntry(id: 'selection', time: '09:00', text: entryText),
    ]);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    final Finder stage = find.byKey(const Key('deck_card_stage'));
    final JournalBloc bloc = tester.element(stage).read<JournalBloc>();
    final String before = bloc.state.selectedDateKey;
    final Finder text = find.byWidgetPredicate(
      (Widget widget) => widget is SelectableText && widget.data == entryText,
    );
    expect(text, findsOneWidget);

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(text),
    );
    await gesture.moveBy(const Offset(-90, 0));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(bloc.state.selectedDateKey, before);
  });
}
