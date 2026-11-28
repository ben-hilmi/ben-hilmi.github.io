import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/core/constants/theme_extras.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/utils/date_utils.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_bloc.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_event.dart';
import 'package:memoria_flutter/presentation/widgets/animated_deck_card.dart';
import 'package:memoria_flutter/presentation/widgets/deck_widgets.dart';
import 'package:memoria_flutter/presentation/widgets/ghost_year.dart';
import 'package:memoria_flutter/presentation/utils/home_deck_layout.dart';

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

  testWidgets(
    'pasif hayalet rakamı 0.92 ölçekle çizilir, vurguyla 1.0a gelir',
    (WidgetTester tester) async {
      Widget tree({required double highlight, bool reduced = false}) =>
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: Center(
                child: GhostDayIndicator(
                  date: DateTime(2026, 11, 25),
                  language: 'tr',
                  tokens: AppThemes.midnight,
                  highlight: highlight,
                ),
              ),
            ),
          );

      double numberScale() => tester
          .widget<Transform>(
            find
                .ancestor(of: find.text('25'), matching: find.byType(Transform))
                .first,
          )
          .transform
          .storage[0];

      await tester.pumpWidget(tree(highlight: 0));
      expect(numberScale(), closeTo(.92, 1e-6));

      await tester.pumpWidget(tree(highlight: 1));
      expect(numberScale(), closeTo(1.0, 1e-6));

      await tester.pumpWidget(tree(highlight: 0, reduced: true));
      expect(numberScale(), closeTo(1.0, 1e-6));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('hayalet gün kısaltması gün sayısının tam altında ortalanır', (
    WidgetTester tester,
  ) async {
    Future<void> verifyCentered(DateTime date, String label) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 64,
              child: Center(
                child: GhostDayIndicator(
                  date: date,
                  language: 'tr',
                  tokens: AppThemes.midnight,
                ),
              ),
            ),
          ),
        ),
      );
      final Rect numberRect = tester.getRect(find.text('${date.day}'));
      final Rect labelRect = tester.getRect(find.text(label));
      expect(labelRect.center.dx, closeTo(numberRect.center.dx, 1.5));
    }

    await verifyCentered(DateTime(2026, 11, 25), 'ÇAR');
    await verifyCentered(DateTime(2026, 11, 27), 'CUM');
    expect(tester.takeException(), isNull);
  });

  testWidgets('yıl captionı sürükleme yönüne göre kısa süreli görünür', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    BlocProvider.of<JournalBloc>(
      tester.element(find.byKey(const Key('deck_card_stage'))),
    ).add(const JournalDateSelected('2026-11-25'));
    await tester.pumpAndSettle();

    final Finder pastCaption = find.byKey(const Key('ghost_year_past_caption'));
    final Finder futureCaption = find.byKey(
      const Key('ghost_year_future_caption'),
    );
    expect(pastCaption, findsNothing);
    expect(futureCaption, findsNothing);

    final Rect pastBand = tester.getRect(
      find.descendant(
        of: find.byKey(const Key('deck_prev_year')),
        matching: find.byKey(const Key('ghost_year_band')),
      ),
    );
    expect(pastBand.height, closeTo(22, .1));

    final Offset center = tester.getCenter(
      find.byKey(const Key('deck_card_stage')),
    );

    final TestGesture futureDrag = await tester.startGesture(center);
    await futureDrag.moveBy(const Offset(0, -96));
    await tester.pump();
    expect(futureCaption, findsOneWidget);
    expect(pastCaption, findsNothing);
    expect(tester.widget<Text>(futureCaption).data, '25 Kasım');
    await futureDrag.cancel();
    await tester.pumpAndSettle();

    final TestGesture pastDrag = await tester.startGesture(center);
    await pastDrag.moveBy(const Offset(0, 96));
    await tester.pump();
    expect(pastCaption, findsOneWidget);
    expect(futureCaption, findsNothing);
    expect(tester.widget<Text>(pastCaption).data, '25 Kasım');
    await pastDrag.cancel();
    await tester.pumpAndSettle();

    expect(pastCaption, findsNothing);
    expect(futureCaption, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('azaltılmış harekette yıl captionı anında görünür', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    BlocProvider.of<JournalBloc>(
      tester.element(find.byKey(const Key('deck_card_stage'))),
    ).add(const JournalDateSelected('2026-11-25'));
    await tester.pumpAndSettle();

    final TestGesture drag = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('deck_card_stage'))),
    );
    await drag.moveBy(const Offset(0, -30));
    await tester.pump();

    final Finder caption = find.byKey(const Key('ghost_year_future_caption'));
    expect(caption, findsOneWidget);
    expect(tester.widget<Text>(caption).data, '25 Kasım');
    final double opacity = tester
        .widgetList<Opacity>(
          find.ancestor(of: caption, matching: find.byType(Opacity)),
        )
        .fold(1.0, (double value, Opacity layer) => value * layer.opacity);
    expect(opacity, 1);

    await drag.cancel();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('pasif hayalet yılı küçültülmüş yazı boyutuyla çizilir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: GhostYear(
            year: 2026,
            yearSuffix: '',
            color: AppThemes.midnight.year.future,
            glow: AppThemes.midnight.year.futureGlow,
            onTap: () {},
          ),
        ),
      ),
    );

    final Text year = tester.widget<Text>(find.text('2026'));
    expect(year.style!.fontSize, MemoriaGeometry.ghostYearFontSize);
    expect(MemoriaGeometry.ghostYearFontSize, lessThan(18));
    expect(
      tester.getRect(find.byKey(const Key('ghost_year_band'))).height,
      closeTo(22, .1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('hayalet yıl üstte yukarı, altta aşağı kaydırılır', (
    WidgetTester tester,
  ) async {
    Future<void> pumpYear({required bool past}) => tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 200,
            child: GhostYear(
              year: 2026,
              yearSuffix: '',
              color: AppThemes.midnight.year.future,
              glow: AppThemes.midnight.year.futureGlow,
              onTap: () {},
              revealPast: past,
            ),
          ),
        ),
      ),
    );

    double shiftDy() => tester
        .widgetList<Transform>(
          find.ancestor(
            of: find.text('2026'),
            matching: find.byType(Transform),
          ),
        )
        .map((Transform layer) => layer.transform.storage[13])
        .first;

    await pumpYear(past: true);
    expect(shiftDy(), closeTo(-MemoriaGeometry.ghostYearHeaderShift, 1e-6));

    await pumpYear(past: false);
    expect(shiftDy(), closeTo(MemoriaGeometry.ghostYearHeaderShift, 1e-6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('küçük yıl boşluğu kartın üst ve alt kenarını büyütür', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    final Finder stageFinder = find.byKey(const Key('deck_card_stage'));
    final BuildContext stageContext = tester.element(stageFinder);
    final Size stageSize = tester.getSize(stageFinder);
    final double bandHeight = GhostYear.bandHeight(stageContext);
    final double extension = HomeDeckLayout.ghostYearCardExtension(
      bandHeight: bandHeight,
      fontSize: GhostYear.scaledFontSize(stageContext),
    );

    expect(bandHeight, closeTo(22, .1));
    expect(
      extension,
      closeTo(
        ((22 - MemoriaGeometry.ghostYearFontSize) / 2 +
                MemoriaGeometry.ghostYearHeaderShift) *
            MemoriaGeometry.ghostYearCardExtensionRatio,
        1e-6,
      ),
    );

    // Kart, üst bandın alt yarısı ve alt bandın üst yarısı kadar uzar.
    final Rect clip = tester
        .widget<ClipRect>(stageFinder)
        .clipper!
        .getClip(stageSize);
    expect(clip.top, closeTo(-bandHeight, 1e-6));
    expect(clip.bottom, closeTo(stageSize.height + extension, 1e-6));

    final List<AnimatedDeckCard> cards = tester
        .widgetList<AnimatedDeckCard>(find.byType(AnimatedDeckCard))
        .toList();
    expect(cards, isNotEmpty);
    for (final AnimatedDeckCard card in cards) {
      expect(
        card.cardSize.height,
        closeTo(stageSize.height + extension * 2, 1e-6),
      );
    }

    // Parite: görsel bant 22 px, dokunma hedefi 44 dp.
    for (final Key yearKey in [
      const Key('deck_prev_year'),
      const Key('deck_next_year'),
    ]) {
      final Finder band = find.descendant(
        of: find.byKey(yearKey),
        matching: find.byKey(const Key('ghost_year_band')),
      );
      final Finder hit = find.descendant(
        of: find.byKey(yearKey),
        matching: find.byKey(const Key('ghost_year_hit_area')),
      );
      expect(tester.getRect(band).height, closeTo(22, .1));
      expect(
        tester.getRect(hit).height,
        greaterThanOrEqualTo(MemoriaGeometry.minimumTouchTarget),
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('dikey sürüklemede karşı yıl rakamı kaybolur', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    final Finder stage = find.byKey(const Key('deck_card_stage'));
    double yearOpacity(String key) => tester
        .widgetList<Opacity>(
          find.ancestor(
            of: find.byKey(Key(key)),
            matching: find.byType(Opacity),
          ),
        )
        .fold(1.0, (double value, Opacity layer) => value * layer.opacity);

    expect(yearOpacity('deck_prev_year'), 1);
    expect(yearOpacity('deck_next_year'), 1);

    final Offset center = tester.getCenter(stage);
    final TestGesture up = await tester.startGesture(center);
    await up.moveBy(const Offset(0, -48));
    await tester.pump();
    expect(yearOpacity('deck_prev_year'), 0);
    expect(yearOpacity('deck_next_year'), 1);
    await up.cancel();
    await tester.pumpAndSettle();
    expect(yearOpacity('deck_prev_year'), 1);
    expect(yearOpacity('deck_next_year'), 1);

    final TestGesture down = await tester.startGesture(center);
    await down.moveBy(const Offset(0, 48));
    await tester.pump();
    expect(yearOpacity('deck_prev_year'), 1);
    expect(yearOpacity('deck_next_year'), 0);
    await down.cancel();
    await tester.pumpAndSettle();
    expect(yearOpacity('deck_prev_year'), 1);
    expect(yearOpacity('deck_next_year'), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('caption büyümeden önce görünür, sonra yıl ile büyür', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<Offset> drag = ValueNotifier<Offset>(Offset.zero);
    addTearDown(drag.dispose);

    Future<void> setDrag(Offset offset) async {
      drag.value = offset;
      await tester.pump();
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 200,
            child: GhostYear(
              year: 2027,
              yearSuffix: '',
              color: AppThemes.midnight.year.future,
              glow: AppThemes.midnight.year.futureGlow,
              onTap: () {},
              revealDateLabel: '25 Kasım',
              dragMotion: drag,
            ),
          ),
        ),
      ),
    );

    final Finder caption = find.byKey(const Key('ghost_year_future_caption'));
    expect(caption, findsNothing);
    expect(_scaledLayers(tester), isEmpty);

    // 18 px: caption eşiği (12) geçildi, büyüme eşiği (24) henüz değil.
    await setDrag(const Offset(0, -18));
    expect(caption, findsOneWidget);
    expect(_scaledLayers(tester), isEmpty);

    // 96 px: büyüme tamamlandı (1 + .25).
    await setDrag(const Offset(0, -96));
    final List<Transform> scaled = _scaledLayers(tester);
    expect(scaled, isNotEmpty);
    expect(
      scaled.first.transform.storage[0],
      closeTo(1 + MemoriaGeometry.ghostYearDragScale, 1e-6),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('alt bantta caption yılın üstünde, üst bantta altındadır', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<Offset> drag = ValueNotifier<Offset>(Offset.zero);
    addTearDown(drag.dispose);

    Widget tree({required bool past}) {
      drag.value = Offset(0, past ? 48 : -48);
      return MaterialApp(
        home: Center(
          child: SizedBox(
            width: 200,
            child: GhostYear(
              year: past ? 2025 : 2027,
              yearSuffix: '',
              color: AppThemes.midnight.year.future,
              glow: AppThemes.midnight.year.futureGlow,
              onTap: () {},
              revealDateLabel: '25 Kasım',
              revealPast: past,
              dragMotion: drag,
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(tree(past: false));
    await tester.pump();
    Rect caption = tester.getRect(
      find.byKey(const Key('ghost_year_future_caption')),
    );
    Rect year = tester.getRect(find.text('2027'));
    expect(caption.bottom, lessThanOrEqualTo(year.top + 1));

    await tester.pumpWidget(tree(past: true));
    await tester.pump();
    caption = tester.getRect(find.byKey(const Key('ghost_year_past_caption')));
    year = tester.getRect(find.text('2025'));
    expect(caption.top, greaterThanOrEqualTo(year.bottom - 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('hayalet yıl sürüklemede derinlik, vurgu ve solma uygular', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<Offset> drag = ValueNotifier<Offset>(Offset.zero);
    addTearDown(drag.dispose);

    Widget tree({bool reduced = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Center(
          child: SizedBox(
            width: 200,
            child: GhostYear(
              year: 2027,
              yearSuffix: '',
              color: AppThemes.midnight.year.future,
              glow: AppThemes.midnight.year.futureGlow,
              highlightColor: AppThemes.midnight.highlight,
              onTap: () {},
              revealDateLabel: '25 Kasım',
              dragMotion: drag,
            ),
          ),
        ),
      ),
    );

    double outerScale() => tester
        .widgetList<Transform>(
          find.ancestor(
            of: find.text('2027'),
            matching: find.byType(Transform),
          ),
        )
        .last
        .transform
        .storage[0];

    double yearOpacity() => tester
        .widgetList<Opacity>(
          find.ancestor(of: find.text('2027'), matching: find.byType(Opacity)),
        )
        .fold(1.0, (double value, Opacity layer) => value * layer.opacity);

    await tester.pumpWidget(tree());
    expect(outerScale(), closeTo(.92, 1e-6));
    expect(yearOpacity(), 1.0);

    // Dikey sürüklemede vurguyla ölçek 1.0'a çıkar, renk highlight'a yaklaşır.
    drag.value = const Offset(0, -72);
    await tester.pump();
    expect(outerScale(), closeTo(1.0, 1e-6));
    final Text highlighted = tester.widget<Text>(find.text('2027'));
    expect(
      highlighted.style!.color,
      Color.lerp(
        AppThemes.midnight.year.future,
        AppThemes.midnight.highlight,
        MemoriaGeometry.ghostDragTint,
      ),
    );

    // Uzun sürüklemede hedef kart yaklaşırken hayalet yıl yumuşakça söner.
    drag.value = const Offset(0, -320);
    await tester.pump();
    expect(yearOpacity(), lessThan(.3));

    await tester.pumpWidget(tree(reduced: true));
    expect(outerScale(), closeTo(1.0, 1e-6));
    expect(yearOpacity(), 1.0);
    expect(tester.takeException(), isNull);
  });
}

/// Yalnızca gerçek büyüme katmanını (`Transform.scale`) seçer; odometre ve
/// caption kaydırması birim ölçekli `Transform.translate`'tir.
List<Transform> _scaledLayers(WidgetTester tester) => tester
    .widgetList<Transform>(find.byType(Transform))
    .where((Transform layer) => layer.transform.storage[0] > 1.001)
    .toList();
