import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/utils/date_utils.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';
import 'package:memoria_flutter/domain/services/pdf_export_service.dart';
import 'package:memoria_flutter/domain/services/swipe_nudge.dart';
import 'package:memoria_flutter/presentation/widgets/ghost_year.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_bloc.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_event.dart';
import 'package:memoria_flutter/presentation/modals/backup_modal.dart';
import 'package:memoria_flutter/presentation/screens/home_deck.dart';
import 'package:memoria_flutter/presentation/screens/settings_screen.dart';
import 'package:memoria_flutter/presentation/utils/deck_card_motion.dart';
import 'package:memoria_flutter/presentation/utils/home_deck_layout.dart';

import '../helpers/faz3_app.dart';
import '../helpers/in_memory_day_store.dart';

class _StubPdfExport implements PdfExportService {
  const _StubPdfExport(this.result);

  final bool result;

  @override
  Future<bool> exportMonth(PdfExportRequest request) async => result;
}

void main() {
  testWidgets('tarih uyarısı yalnız başka bir güne yazarken görünür', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(buildFaz3App().app);
    await tester.pumpAndSettle();
    final Finder field = find.byKey(const Key('composer_input'));
    final Finder notice = find.byKey(const Key('composer_date_notice'));
    final Finder stage = find.byKey(const Key('deck_card_stage'));
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(notice, findsNothing);
    tester.widget<TextField>(field).focusNode!.unfocus();

    tester
        .element(stage)
        .read<JournalBloc>()
        .add(const JournalDateSelected('2000-11-22'));
    await tester.pumpAndSettle();
    expect(notice, findsNothing);
    await tester.enterText(field, 'Geçmiş güne yazılan not');
    await tester.pumpAndSettle();
    expect(find.text('22 Kasım 2000 tarihine yazıyorsun'), findsOneWidget);
    expect(tester.getRect(notice).bottom, lessThan(tester.getRect(field).top));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('composer_send')));
    await tester.pumpAndSettle();
    expect(find.text('Geçmiş güne yazılan not'), findsOneWidget);
    tester.widget<TextField>(field).focusNode!.unfocus();
    await tester.pumpAndSettle();
    expect(notice, findsNothing);
  });

  testWidgets(
    'komşu gün sayıları sığar, kaydırmayı izler ve iptalde geri gelir',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 620);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(buildFaz3App().app);
      await tester.pumpAndSettle();
      // Açılış odağı ilk kaydırmada kalkar; geometri ölçümünü bu geçişten
      // ayırmak için besteci odaktan erken çıkarılır.
      tester
          .widget<TextField>(find.byKey(const Key('composer_input')))
          .focusNode!
          .unfocus();
      await tester.pumpAndSettle();
      final Finder stage = find.byKey(const Key('deck_card_stage'));
      tester
          .element(stage)
          .read<JournalBloc>()
          .add(const JournalDateSelected('2026-11-22'));
      await tester.pumpAndSettle();

      final Rect card = tester.getRect(
        find.byKey(const Key('deck_card_offset_2026-11-22')),
      );
      final Finder previous = find.descendant(
        of: find.byKey(const Key('deck_ghost_previous_day')),
        matching: find.text('21'),
      );
      final Finder next = find.descendant(
        of: find.byKey(const Key('deck_ghost_next_day')),
        matching: find.text('23'),
      );
      expect(previous, findsOneWidget);
      expect(next, findsOneWidget);
      expect(tester.getRect(previous).right, lessThanOrEqualTo(card.left));
      expect(tester.getRect(next).left, greaterThanOrEqualTo(card.right));

      for (final (Finder incoming, Finder opposite, double direction) in [
        (previous, next, 1.0),
        (next, previous, -1.0),
      ]) {
        final Rect rest = tester.getRect(incoming);
        final Rect oppositeRest = tester.getRect(opposite);
        final TestGesture gesture = await tester.startGesture(card.center);
        await gesture.moveBy(Offset(direction * 28, 0));
        await tester.pump();
        expect(tester.getRect(incoming).width, greaterThan(rest.width * 1.6));

        await gesture.moveBy(Offset(direction * 32, 0));
        await tester.pump();
        final Rect following = tester.getRect(incoming);
        expect(following.width, greaterThan(rest.width * 2));
        expect(following.left, greaterThanOrEqualTo(0));
        expect(following.right, lessThanOrEqualTo(360));
        expect(
          (following.center.dx - rest.center.dx) * direction,
          greaterThan(0),
        );
        expect(tester.getRect(opposite), oppositeRest);

        await gesture.moveBy(Offset(direction * 110, 0));
        await tester.pump();
        final Iterable<Opacity> layers = tester.widgetList<Opacity>(
          find.ancestor(of: incoming, matching: find.byType(Opacity)),
        );
        expect(layers.map((layer) => layer.opacity), contains(0.0));

        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(tester.getRect(incoming), rest);
      }
    },
  );

  testWidgets('yeniden açılan taslak kendi gününde kaydedilir', (
    WidgetTester tester,
  ) async {
    final InMemoryDayStore store = InMemoryDayStore();
    final InMemoryKeyStore keys = InMemoryKeyStore();
    JournalRepositoryImpl openJournal() =>
        JournalRepositoryImpl(dayStore: store, keyManager: KeyManager(keys));

    final String today = JournalDateUtils.todayKey();
    final String previousDay = JournalDateUtils.key(
      JournalDateUtils.addDays(JournalDateUtils.parse(today), -1),
    );
    final Finder input = find.byKey(const Key('composer_input'));
    final Finder stage = find.byKey(const Key('deck_card_stage'));
    final JournalRepositoryImpl first = openJournal();
    await tester.pumpWidget(buildFaz3App(journalRepository: first).app);
    await tester.pumpAndSettle();
    final JournalBloc bloc = tester.element(stage).read<JournalBloc>();
    bloc.add(JournalDateSelected(previousDay));
    await tester.pumpAndSettle();

    await tester.enterText(input, 'Kapanıştan önce');
    await tester.enterText(input, 'Kapanıştan hemen önce yazılan taslak');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pumpWidget(const SizedBox.shrink());
    await first.close();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    final JournalRepositoryImpl second = openJournal();
    await tester.pumpWidget(buildFaz3App(journalRepository: second).app);
    await tester.pumpAndSettle();
    expect(
      tester.element(stage).read<JournalBloc>().state.selectedDateKey,
      previousDay,
    );
    expect(
      tester.widget<TextField>(input).controller!.text,
      'Kapanıştan hemen önce yazılan taslak',
    );
    expect(await second.snapshot(), isEmpty);

    const String savedText = 'Yeniden açtıktan sonra tamamlanan not';
    await tester.enterText(input, savedText);
    await tester.tap(find.byKey(const Key('composer_send')));
    await tester.pumpAndSettle();
    expect((await second.snapshot())[previousDay]!.single.text, savedText);
    expect(await second.latestDraft(), isNull);
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await second.close();

    final JournalRepositoryImpl third = openJournal();
    expect(await third.latestDraft(), isNull);
    expect((await third.snapshot())[previousDay]!.single.text, savedText);
    await third.close();
  });

  testWidgets(
    'geniş takvim kartla aynı günü seçer ve daralınca taslak korunur',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1024, 768);
      addTearDown(tester.view.reset);
      final bundle = buildFaz3App();
      final DateTime today = JournalDateUtils.parse(
        JournalDateUtils.todayKey(),
      );
      final String target = JournalDateUtils.key(
        DateTime(today.year, today.month + 1, 7),
      );
      await tester.pumpWidget(bundle.app);
      await tester.pumpAndSettle();
      final Finder calendar = find.byKey(const Key('home_calendar_pane'));
      final Finder stage = find.byKey(const Key('deck_card_stage'));
      final Finder input = find.byKey(const Key('composer_input'));
      expect(
        tester.getRect(calendar).right,
        lessThanOrEqualTo(tester.getRect(stage).left),
      );
      expect(find.byKey(const Key('calendar_close')), findsNothing);
      final JournalBloc bloc = tester.element(stage).read<JournalBloc>();
      await tester.tap(find.byKey(const Key('calendar_next_month')));
      await tester.pumpAndSettle();
      expect(bloc.state.selectedDateKey, JournalDateUtils.todayKey());
      await tester.tap(find.byKey(Key('calendar_day_$target')));
      await tester.pumpAndSettle();
      expect(bloc.state.selectedDateKey, target);
      expect(calendar, findsOneWidget);
      await tester.drag(stage, const Offset(0, -145));
      await tester.pumpAndSettle();
      final DateTime advanced = JournalDateUtils.addYears(
        JournalDateUtils.parse(target),
        1,
      );
      final String advancedKey = JournalDateUtils.key(advanced);
      expect(bloc.state.selectedDateKey, advancedKey);
      expect(find.byKey(Key('calendar_day_$advancedKey')), findsOneWidget);
      const String draft = 'Geniş ekrandan devam eden not';
      await tester.enterText(input, draft);
      await tester.pumpAndSettle();
      final String nearby = JournalDateUtils.key(
        JournalDateUtils.addDays(advanced, 1),
      );
      await tester.tap(find.byKey(Key('calendar_day_$nearby')));
      await tester.pumpAndSettle();
      expect(bloc.state.selectedDateKey, advancedKey);
      tester.view.physicalSize = const Size(1024, 430);
      await tester.pumpAndSettle();
      await tester.dragFrom(tester.getCenter(calendar), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('calendar_day_$advancedKey')), findsOneWidget);
      tester.view.physicalSize = const Size(360, 720);
      await tester.pumpAndSettle();
      expect(calendar, findsNothing);
      expect(tester.widget<TextField>(input).controller!.text, draft);
      await tester.tap(find.byKey(const Key('composer_send')));
      await tester.pumpAndSettle();
      expect(
        (await bundle.journal.snapshot())[advancedKey]!.single.text,
        draft,
      );
    },
  );

  testWidgets('çok geniş pencerede takvim, kart ve anı paneli yan yana durur', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(buildFaz3App().app);
    await tester.pumpAndSettle();

    final Finder calendar = find.byKey(const Key('home_calendar_pane'));
    final Finder stage = find.byKey(const Key('deck_card_stage'));
    final Finder memory = find.byKey(const Key('home_memory_pane'));

    expect(calendar, findsOneWidget);
    expect(memory, findsOneWidget);
    expect(
      tester.getRect(calendar).right,
      lessThanOrEqualTo(tester.getRect(stage).left),
    );
    expect(
      tester.getRect(stage).right,
      lessThanOrEqualTo(tester.getRect(memory).left),
    );
    expect(find.byKey(const Key('home_memory_random')), findsOneWidget);

    // Daralınca sağ panel kalkar, takvim ve kart korunur.
    tester.view.physicalSize = const Size(1024, 768);
    await tester.pumpAndSettle();
    expect(memory, findsNothing);
    expect(calendar, findsOneWidget);
  });

  testWidgets('odak modu yan panelleri kapatır ve tercihi saklar', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 900);
    addTearDown(tester.view.reset);
    final bundle = buildFaz3App();

    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home_calendar_pane')), findsOneWidget);
    expect(find.byKey(const Key('home_memory_pane')), findsOneWidget);
    expect(find.byKey(const Key('desktop_focus_toggle')), findsOneWidget);
    expect(find.byKey(const Key('desktop_chrome_settings')), findsOneWidget);

    await tester.tap(find.byKey(const Key('desktop_focus_toggle')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home_calendar_pane')), findsNothing);
    expect(find.byKey(const Key('home_memory_pane')), findsNothing);
    expect(find.byKey(const Key('deck_card_stage')), findsOneWidget);
    expect(await bundle.preferences.read(AppConstants.prefFocusMode), '1');

    // Aynı tercihle yeniden açılışta odak modu korunur.
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home_calendar_pane')), findsNothing);
    expect(find.byKey(const Key('home_memory_pane')), findsNothing);
  });

  testWidgets('hayalet yıllar kart ile üst ve alt çubukları ortalar', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildFaz3App().app);
    await tester.pumpAndSettle();

    final Rect card = tester.getRect(find.byKey(const Key('deck_card_stage')));
    final Rect top = tester.getRect(
      find.byKey(const Key('deck_top_safe_area')),
    );
    final Rect dock = tester.getRect(
      find.byKey(const Key('deck_composer_dock')),
    );
    final Offset previousYear = tester.getCenter(
      find.byKey(const Key('deck_prev_year')),
    );
    final Offset nextYear = tester.getCenter(
      find.byKey(const Key('deck_next_year')),
    );

    expect(top.bottom, 24);
    expect(card.top - top.bottom, 22);
    expect(dock.top - card.bottom, 22);
    expect(previousYear.dy, (top.bottom + card.top) / 2);
    expect(nextYear.dy, (card.bottom + dock.top) / 2);

    final Rect capsule = tester.getRect(
      find.byKey(const Key('composer_capsule')),
    );
    final Rect surface = tester.getRect(
      find.byKey(const Key('deck_dock_backdrop')),
    );
    final Rect focusedCard = tester.getRect(
      find.byKey(Key('deck_card_offset_${JournalDateUtils.todayKey()}')),
    );
    expect(surface.top, lessThan(focusedCard.top));
    expect(surface.left, lessThan(focusedCard.left));
    expect(surface.right, greaterThan(focusedCard.right));
    expect(focusedCard.bottom, lessThan(nextYear.dy));
    expect(surface.bottom, dock.bottom);
    expect(surface.contains(nextYear), isTrue);
    expect(surface.contains(capsule.bottomRight), isTrue);
    // Zar ve gönder, büyüyen kapsülün alt tabanına yaslanır; ortaya hizalı
    // değildir (çok satırlı notta askıda kalma sorunu).
    expect(
      tester.getBottomLeft(find.byKey(const Key('composer_dice'))).dy,
      closeTo(capsule.bottom, 1.0),
    );
    expect(
      tester.getBottomLeft(find.byKey(const Key('composer_send'))).dy,
      closeTo(capsule.bottom, 1.0),
    );
  });

  testWidgets('hayalet yıl etiketleri kart ofset penceresinde açılır', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildFaz3App().app);
    await tester.pumpAndSettle();

    final GhostYear next = tester.widget<GhostYear>(
      find.byKey(const Key('deck_next_year')),
    );
    final GhostYear prev = tester.widget<GhostYear>(
      find.byKey(const Key('deck_prev_year')),
    );
    // PARITY_CONTRACT §5: kart yukarıda 59-63% (gelecek), aşağıda 81-85%
    // (geçmiş) aralığında hareket eder; etiketler aynı pencerede açılmalı.
    expect(next.revealPast, isFalse);
    expect(prev.revealPast, isTrue);
    expect(SwipeNudgeVisual.futureReveal(.61), greaterThan(.5));
    expect(SwipeNudgeVisual.futureReveal(.83), 0);
    expect(SwipeNudgeVisual.pastReveal(.83), greaterThan(.5));
    expect(SwipeNudgeVisual.pastReveal(.61), 0);
  });

  testWidgets('kaydırmada çapraz göstergeler ve kart düğmeleri gizlenir', (
    WidgetTester tester,
  ) async {
    final bundle = buildFaz3App();
    final DateTime today = JournalDateUtils.parse(JournalDateUtils.todayKey());
    for (final date in [today, JournalDateUtils.addDays(today, 1)]) {
      final String key = JournalDateUtils.key(date);
      await bundle.journal.upsertDay(key, [
        JournalEntry(id: key, time: '09:00', text: 'Odak testi notu'),
      ]);
    }
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    final Finder stage = find.byKey(const Key('deck_card_stage'));
    final Finder settings = find.byKey(const Key('deck_settings'));
    final Finder menu = find.byKey(const Key('entry-options-btn'));
    final Finder todayButton = find.byKey(const Key('morph_fab_today'));
    final Finder nextYear = find.byKey(const Key('deck_next_year'));
    final double yearAtRest = tester.getCenter(nextYear).dy;
    double opacity(String key) => tester
        .widgetList<Opacity>(
          find.ancestor(
            of: find.byKey(Key(key)),
            matching: find.byType(Opacity),
          ),
        )
        .fold(1.0, (value, layer) => value * layer.opacity);

    final Finder paper = find.byKey(const Key('deck_dock_backdrop'));
    final Finder composer = find.byKey(const Key('deck_composer_dock'));
    final Rect restingPaper = tester.getRect(paper);
    final Rect restingComposer = tester.getRect(composer);
    for (final Offset delta in const <Offset>[
      Offset(-130, 0),
      Offset(0, -36),
      Offset(0, 36),
    ]) {
      expect(settings.hitTestable(), findsOneWidget);
      expect(menu.hitTestable(), findsOneWidget);
      final pointer = await tester.startGesture(tester.getCenter(stage));
      await pointer.moveBy(delta);
      await tester.pump();

      final bool horizontal = delta.dx != 0;
      final Rect stageBounds = tester.getRect(stage);
      final Rect clip = tester
          .widget<ClipRect>(stage)
          .clipper!
          .getClip(stageBounds.size);
      final Rect safeArea = tester.getRect(
        find.byKey(const Key('deck_top_safe_area')),
      );
      final double cardExtension = HomeDeckLayout.ghostYearCardExtension(
        bandHeight: GhostYear.bandHeight(tester.element(stage)),
        fontSize: GhostYear.scaledFontSize(tester.element(stage)),
      );
      expect(stageBounds.top + clip.top, safeArea.bottom);
      if (horizontal) {
        // Yatay kaydırmada alt bant yalnızca büyüyen kart kenarını kapsar.
        expect(clip.bottom, stageBounds.height + cardExtension);
      } else {
        expect(stageBounds.top + clip.bottom, restingComposer.top);
      }
      expect(tester.getRect(paper), restingPaper);
      expect(tester.getRect(composer), restingComposer);
      // Yatay: iki yıl gizli. Dikey: yalnızca karşı yıl gizli (§9.4).
      expect(opacity('deck_prev_year'), horizontal || delta.dy < 0 ? 0 : 1);
      expect(opacity('deck_next_year'), horizontal || delta.dy > 0 ? 0 : 1);
      for (final String key in [
        'deck_ghost_previous_day',
        'deck_ghost_next_day',
      ]) {
        expect(opacity(key), horizontal ? greaterThan(0) : 0);
      }
      expect(settings.hitTestable(), findsNothing);
      expect(menu.hitTestable(), findsNothing);
      expect(todayButton.hitTestable(), findsNothing);
      // `YearParallax` yalnızca hedef yılı izler; aşağı kaydırmada gelecek
      // yıl sabit kalır (§9.4).
      final double expectedYearDy = horizontal || delta.dy > 0
          ? yearAtRest
          : yearAtRest + delta.dy * .06;
      expect(tester.getCenter(nextYear).dy, closeTo(expectedYearDy, .1));

      await pointer.up();
      // Yayı oturması ve hayalet odometresi ayrı pompalarla tamamlanır.
      // `pumpAndSettle`, odometre animasyonu boyunca sanal saati 180 ms'lik
      // kontrol geri dönüş sayacının ötesine taşır ve sayacı erken ateşlerdi
      // (PARITY_CONTRACT §9.1 — hayalet premium katmanı).
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(settings.hitTestable(), findsNothing);
      expect(menu.hitTestable(), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      expect(settings.hitTestable(), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(settings.hitTestable(), findsOneWidget);
      expect(menu.hitTestable(), findsOneWidget);
      expect(todayButton.hitTestable(), findsOneWidget);
    }
  });

  testWidgets('composer ile eklenen not karta ve repository ye yazılır', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('composer_input')),
      'Widget testi notu',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer_send')));
    await tester.pumpAndSettle();

    expect(find.text('Widget testi notu'), findsOneWidget);
    final String today = JournalDateUtils.todayKey();
    final List<JournalEntry> saved =
        (await bundle.journal.snapshot())[today] ?? <JournalEntry>[];
    expect(saved.single.text, 'Widget testi notu');
  });

  testWidgets('arama uzun günde doğru notu açar ve sorguya geri döner', (
    WidgetTester tester,
  ) async {
    final bundle = buildFaz3App();
    final String day = JournalDateUtils.key(
      JournalDateUtils.addDays(
        JournalDateUtils.parse(JournalDateUtils.todayKey()),
        -2,
      ),
    );
    await bundle.journal.upsertDay(day, [
      for (int i = 0; i < 40; i++)
        JournalEntry(
          id: 'search-$i',
          time: '09:00',
          text: i == 38 ? 'Aranan özel kayıt' : 'Günlük kayıt $i',
        ),
    ]);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();
    final Finder openSearch = find.byKey(const Key('deck_search'));
    final Finder query = find.byKey(const Key('search_input'));
    await tester.tap(openSearch);
    await tester.pumpAndSettle();
    await tester.enterText(query, 'Aranan özel');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('search_result_$day')));
    await tester.pumpAndSettle();
    final Finder highlight = find.byKey(const Key('memory_highlighted_entry'));
    expect(highlight, findsOneWidget);
    final Rect stage = tester.getRect(find.byKey(const Key('deck_card_stage')));
    expect(stage.contains(tester.getCenter(highlight)), isTrue);
    await tester.tap(openSearch);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(query).controller!.text, 'Aranan özel');
  });

  testWidgets('takvimden seçilen tarih BLoC state ine yansır', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    final String target = JournalDateUtils.key(
      JournalDateUtils.addDays(DateTime.now(), -1),
    );
    await tester.tap(find.byKey(const Key('deck_calendar_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('calendar_day_$target')));
    await tester.pumpAndSettle();

    final JournalBloc bloc = BlocProvider.of<JournalBloc>(
      tester.element(find.byType(HomeDeck)),
    );
    expect(bloc.state.selectedDateKey, target);
  });

  testWidgets('altı tema ayarlar zemini ve kart yüzeyini birlikte günceller', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();
    // Ayarlar artık dialog değil gerçek sayfa route'u; zemin ve kart yüzeyi
    // aynı tema belirteçlerinden beslenir.
    final Finder page = find.byKey(const Key('settings_page_scaffold'));
    expect(page, findsOneWidget);
    final settingsList = find.byKey(const Key('settings_scroll'));
    final Element listElement = tester.element(settingsList);

    for (final id in ['light', 'dim', 'glass', 'sage', 'blossom', 'midnight']) {
      final Finder tile = find.byKey(Key('theme_$id'));
      await tester.tap(tile);
      await tester.pumpAndSettle();

      final ThemeTokens tokens = AppThemes.byId(id);
      expect(
        tester.widget<Scaffold>(page).backgroundColor,
        tokens.appBg,
        reason: id,
      );
      expect(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration! as BoxDecoration).color == tokens.entryBg,
        ),
        findsWidgets,
        reason: id,
      );
      expect(tester.element(settingsList), same(listElement));

      final bool unlocked = bundle.theme.isUnlocked(id);
      final IconData indicator = unlocked
          ? Icons.check_circle
          : Icons.visibility_outlined;
      expect(
        find.descendant(of: tile, matching: find.byIcon(indicator)),
        findsOneWidget,
      );
      expect(bundle.theme.current.id, unlocked ? id : 'glass');
      expect(
        await bundle.preferences.read('diary_theme'),
        unlocked ? id : 'glass',
      );
    }
  });

  testWidgets('premium tema kilitli, ödül sonrası açılır', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme_blossom')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reward_unlock')), findsOneWidget);

    await tester.tap(find.byKey(const Key('reward_unlock')));
    await tester.pumpAndSettle();
    expect(bundle.theme.isUnlocked('blossom'), isTrue);
  });

  testWidgets('zaman çizelgesi merkezî modal olarak açılır', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await bundle.journal.upsertDay(JournalDateUtils.todayKey(), <JournalEntry>[
      const JournalEntry(id: 'a', time: '09:00', text: 'Zaman çizelgesi'),
    ]);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_timeline_toggle')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('timeline_modal')), findsOneWidget);
    expect(find.textContaining('Zaman çizelgesi'), findsWidgets);

    await tester.tap(find.byKey(const Key('timeline_modal_close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('timeline_modal')), findsNothing);
  });

  testWidgets('tema durumu değişince ana ekran yeniden yaratılmaz', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    const String draft = 'Tema değişiminde korunan taslak';
    await tester.enterText(find.byKey(const Key('composer_input')), draft);
    await tester.pump();

    // ThemeBloc yeni durum yayınladığında BlocBuilder yeniden build olur.
    // HomeDeck korunmazsa besteci sıfırlanır ve bekleyen reklam akışları
    // dispose edilmiş notifier'lara yazmaya çalışır.
    await bundle.theme.select('dim');
    await tester.pumpAndSettle();

    expect(find.text(draft), findsOneWidget);
  });

  testWidgets('not menüsü: silme geri alınabilir toast gösterir', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await bundle.journal.upsertDay(JournalDateUtils.todayKey(), <JournalEntry>[
      const JournalEntry(id: 'a', time: '09:00', text: 'Silinecek not'),
    ]);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('entry-options-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('entry_menu_delete')));
    await tester.pumpAndSettle();

    expect(find.text('Silinecek not'), findsNothing);
    expect(find.text('Not silindi'), findsOneWidget);
    expect(find.text('Geri al'), findsOneWidget);

    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();

    expect(find.text('Silinecek not'), findsOneWidget);
  });

  testWidgets('not menüsü: renk seçimi notu günceller', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await bundle.journal.upsertDay(JournalDateUtils.todayKey(), <JournalEntry>[
      const JournalEntry(id: 'a', time: '09:00', text: 'Renkli not'),
    ]);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('entry-options-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('entry_color_yellow')));
    await tester.pumpAndSettle();

    final List<JournalEntry> saved =
        (await bundle.journal.snapshot())[JournalDateUtils.todayKey()] ??
        <JournalEntry>[];
    expect(saved.single.color, 'yellow');
  });

  testWidgets('not menüsü: düzenle composer ı doldurur ve günceller', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await bundle.journal.upsertDay(JournalDateUtils.todayKey(), <JournalEntry>[
      const JournalEntry(id: 'a', time: '09:00', text: 'Eski metin'),
    ]);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('entry-options-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('entry_menu_edit')));
    await tester.pumpAndSettle();

    final TextField input = tester.widget<TextField>(
      find.byKey(const Key('composer_input')),
    );
    expect(input.controller!.text, 'Eski metin');

    await tester.enterText(
      find.byKey(const Key('composer_input')),
      'Yeni metin',
    );
    await tester.tap(find.byKey(const Key('composer_send')));
    await tester.pumpAndSettle();

    expect(find.text('Yeni metin'), findsOneWidget);
    expect(find.text('Eski metin'), findsNothing);
    final List<JournalEntry> saved =
        (await bundle.journal.snapshot())[JournalDateUtils.todayKey()] ??
        <JournalEntry>[];
    expect(saved.single.id, 'a');
    expect(saved.single.text, 'Yeni metin');
  });

  testWidgets('not menüsü: kopyala panoya yazar ve toast gösterir', (
    WidgetTester tester,
  ) async {
    final List<MethodCall> calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final Faz3AppBundle bundle = buildFaz3App();
    await bundle.journal.upsertDay(JournalDateUtils.todayKey(), <JournalEntry>[
      const JournalEntry(id: 'a', time: '09:00', text: 'Kopyalanacak'),
    ]);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('entry-options-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('entry_menu_copy')));
    await tester.pumpAndSettle();

    expect(
      calls.any((MethodCall call) => call.method == 'Clipboard.setData'),
      isTrue,
    );
    // Başarı toast'ının zamanlayıcısını boşalt.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('yedekleme kadansı ana ekran reklam motoruna bağlı', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();

    final SettingsScreen settings = tester.widget<SettingsScreen>(
      find.byType(SettingsScreen),
    );
    await tester.scrollUntilVisible(
      find.byType(BackupActionsSection),
      160,
      scrollable: find.descendant(
        of: find.byKey(const Key('settings_scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    final BackupActionsSection backup = tester.widget<BackupActionsSection>(
      find.byType(BackupActionsSection),
    );
    expect(settings.onCadenceAction, isNotNull);
    expect(backup.onCompleted, isNotNull);

    // Üç aksiyon kadans eşiğine ulaşır; callback doğrudan showInterstitial
    // değil, ana ekranın AdCadenceEngine'ini tetiklemeli.
    settings.onCadenceAction!();
    settings.onCadenceAction!();
    settings.onCadenceAction!();
    await tester.pumpAndSettle();
    expect(bundle.ads.interstitialShows, 1);
  });

  testWidgets('PDF paylaşımı iptal edilirse takvim açık kalır, hata görünmez', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App(
      pdfExport: const _StubPdfExport(false),
    );
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_calendar_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('calendar_pdf_export')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('calendar_month_grid')), findsOneWidget);
    expect(find.byKey(const Key('calendar_pdf_status')), findsNothing);
  });

  testWidgets('PDF paylaşımı tamamlanınca takvim kapanır', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App(
      pdfExport: const _StubPdfExport(true),
    );
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_calendar_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('calendar_pdf_export')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('calendar_month_grid')), findsNothing);
  });

  testWidgets('dikey yukarı kaydırma aynı tarihte gelecek yıla geçer', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    final JournalBloc bloc = BlocProvider.of<JournalBloc>(
      tester.element(find.byType(HomeDeck)),
    );
    final DateTime before = JournalDateUtils.parse(bloc.state.selectedDateKey);

    await tester.drag(
      find.byKey(const Key('deck_card_stage')),
      const Offset(0, -160),
    );
    await tester.pumpAndSettle();

    final DateTime after = JournalDateUtils.parse(bloc.state.selectedDateKey);
    expect(after.year, before.year + 1);
    expect(after.month, before.month);
    expect(after.day, before.day);
    // Yıl sıçraması ara günler için reklam kadansı yakmamalı.
    expect(bundle.ads.interstitialShows, 0);
  });

  testWidgets('dikey aşağı kaydırma aynı tarihte geçen yıla geçer', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    final JournalBloc bloc = BlocProvider.of<JournalBloc>(
      tester.element(find.byType(HomeDeck)),
    );
    final DateTime before = JournalDateUtils.parse(bloc.state.selectedDateKey);

    await tester.drag(
      find.byKey(const Key('deck_card_stage')),
      const Offset(0, 160),
    );
    await tester.pumpAndSettle();

    final DateTime after = JournalDateUtils.parse(bloc.state.selectedDateKey);
    expect(after.year, before.year - 1);
    expect(after.month, before.month);
    expect(after.day, before.day);
  });

  testWidgets('yatay kaydırma gün değiştirir', (WidgetTester tester) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    final JournalBloc bloc = BlocProvider.of<JournalBloc>(
      tester.element(find.byType(HomeDeck)),
    );
    final DateTime before = JournalDateUtils.parse(bloc.state.selectedDateKey);

    await tester.fling(
      find.byKey(const Key('deck_card_stage')),
      const Offset(-300, 0),
      1200,
    );
    await tester.pumpAndSettle();

    final DateTime after = JournalDateUtils.parse(bloc.state.selectedDateKey);
    expect(after, JournalDateUtils.addDays(before, 1));
  });

  testWidgets('kart parmağı izler ve kısa hareket aynı güne döner', (
    tester,
  ) async {
    final bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();
    final Finder stage = find.byKey(const Key('deck_card_stage'));
    final JournalBloc bloc = tester.element(stage).read<JournalBloc>();
    final String selected = bloc.state.selectedDateKey;
    final Finder card = find.byKey(Key('deck_card_offset_$selected'));
    for (final Offset delta in [
      const Offset(-36, 0),
      const Offset(36, 0),
      const Offset(0, -36),
      const Offset(0, 36),
    ]) {
      final TestGesture pointer = await tester.startGesture(
        tester.getCenter(stage),
      );
      await pointer.moveBy(delta);
      await tester.pump();
      final Transform moving = tester.widget<Transform>(card);
      expect(moving.transform.getTranslation().x, delta.dx);
      expect(moving.transform.getTranslation().y, delta.dy);
      expect(bloc.state.selectedDateKey, selected);
      await pointer.up();
      await tester.pumpAndSettle();
      expect(tester.widget<Transform>(card).transform.getTranslation().x, 0);
      expect(tester.widget<Transform>(card).transform.getTranslation().y, 0);
      expect(bloc.state.selectedDateKey, selected);
    }
  });

  testWidgets('iki yatay yönde hedef gün parmak basılıyken içeri girer', (
    tester,
  ) async {
    final bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();
    final Finder stage = find.byKey(const Key('deck_card_stage'));
    final JournalBloc bloc = tester.element(stage).read<JournalBloc>();
    for (final int step in [-1, 1]) {
      final String start = bloc.state.selectedDateKey;
      final String next = JournalDateUtils.key(
        JournalDateUtils.addDays(JournalDateUtils.parse(start), step),
      );
      final TestGesture pointer = await tester.startGesture(
        tester.getCenter(stage),
      );
      await pointer.moveBy(Offset(-130.0 * step, 0));
      await tester.pump();
      final Finder incoming = find.byKey(Key('deck_card_offset_$next'));
      final Transform target = tester.widget<Transform>(incoming);
      expect(
        target.transform.getTranslation().x.abs(),
        lessThan(DeckCardMotion.restHorizontal),
      );
      expect(
        tester
            .widget<Opacity>(find.byKey(Key('deck_card_opacity_$next')))
            .opacity,
        greaterThan(DeckCardMotion.restOpacity),
      );
      expect(bloc.state.selectedDateKey, start);
      await pointer.up();
      await tester.pumpAndSettle();
      expect(bloc.state.selectedDateKey, next);
    }
  });

  testWidgets('kaydırılabilir not listesi dikey yıl kaydırmasını yer', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await bundle.journal.upsertDay(
      JournalDateUtils.todayKey(),
      List<JournalEntry>.generate(
        14,
        (int i) => JournalEntry(
          id: 'not_$i',
          time: '09:${i.toString().padLeft(2, '0')}',
          text:
              'Uzun not $i — not listesinin kaydırılabilmesi için '
              'yeterince uzun bir açıklama metni.',
        ),
      ),
    );
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    final JournalBloc bloc = BlocProvider.of<JournalBloc>(
      tester.element(find.byType(HomeDeck)),
    );
    final String before = bloc.state.selectedDateKey;

    await tester.drag(
      find.byKey(const Key('deck_card_stage')),
      const Offset(0, -160),
    );
    await tester.pumpAndSettle();

    expect(bloc.state.selectedDateKey, before);
  });

  testWidgets(
    'iki dikey yönde hedef yıl bırakılmadan görünür ve tek geçiş yapılır',
    (tester) async {
      final bundle = buildFaz3App();
      await tester.pumpWidget(bundle.app);
      await tester.pumpAndSettle();

      final Finder stage = find.byKey(const Key('deck_card_stage'));
      final JournalBloc bloc = tester.element(stage).read<JournalBloc>();
      for (final int step in [-1, 1]) {
        final String start = bloc.state.selectedDateKey;
        final String yearKey = JournalDateUtils.key(
          JournalDateUtils.addYears(JournalDateUtils.parse(start), step),
        );
        final Finder incoming = find.byKey(Key('deck_card_offset_$yearKey'));
        final Finder current = find.byKey(Key('deck_card_offset_$start'));
        final TestGesture pointer = await tester.startGesture(
          tester.getCenter(stage),
        );
        await pointer.moveBy(Offset(0, -140.0 * step));
        await tester.pump();

        expect(
          tester.getRect(incoming).overlaps(tester.getRect(stage)),
          isTrue,
        );
        expect(
          tester.widget<Transform>(current).transform.getTranslation().y,
          -140 * step,
        );
        expect(
          tester
              .widget<Opacity>(find.byKey(Key('deck_card_opacity_$yearKey')))
              .opacity,
          greaterThan(DeckCardMotion.restOpacity),
        );
        expect(bloc.state.selectedDateKey, start);
        await pointer.up();
        await tester.pump(const Duration(milliseconds: 100));
        expect(bloc.state.selectedDateKey, start);
        await tester.pumpAndSettle();
        expect(bloc.state.selectedDateKey, yearKey);
      }
    },
  );

  testWidgets('bugüne dön FAB farklı tarihte açılır, bekleyince küçülür', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('morph_fab_today')), findsNothing);

    await tester.tap(find.byKey(const Key('deck_next_year')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('morph_fab_today')), findsOneWidget);
    expect(find.text('BUGÜN'), findsOneWidget);
    expect(find.text('DÖN'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('morph_fab_today'))).width,
      closeTo(MemoriaGeometry.fabExpanded, 1),
    );

    await tester.pump(MemoriaGeometry.fabCollapseDelay);
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byKey(const Key('morph_fab_today'))).width,
      closeTo(MemoriaGeometry.fabCollapsed, 1),
    );

    await tester.tap(find.byKey(const Key('deck_next_year')));
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byKey(const Key('morph_fab_today'))).width,
      closeTo(MemoriaGeometry.fabExpanded, 1),
    );
  });

  testWidgets('rastgele anı notun tarihine atlar ve notu vurgular', (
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

    const String draft = 'Taslak korunmalı';
    await tester.enterText(find.byKey(const Key('composer_input')), draft);
    final JournalBloc bloc = BlocProvider.of<JournalBloc>(
      tester.element(find.byType(HomeDeck)),
    );
    expect(bloc.state.selectedDateKey, JournalDateUtils.todayKey());

    await tester.tap(find.byKey(const Key('composer_dice')));
    await tester.pumpAndSettle();

    expect(bloc.state.selectedDateKey, yesterday);
    expect(find.byKey(const Key('memory_highlighted_entry')), findsOneWidget);
    expect(find.text('Rastgele anı'), findsOneWidget);
    final TextField input = tester.widget<TextField>(
      find.byKey(const Key('composer_input')),
    );
    expect(input.controller!.text, draft);
  });

  testWidgets('rastgele anı bir sonraki seçimde son notu dışlar', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    final String dayA = JournalDateUtils.key(
      JournalDateUtils.addDays(DateTime.now(), -1),
    );
    final String dayB = JournalDateUtils.key(
      JournalDateUtils.addDays(DateTime.now(), -2),
    );
    await bundle.journal.upsertDay(dayA, <JournalEntry>[
      const JournalEntry(id: 'random_a', time: '09:00', text: 'Anı A'),
    ]);
    await bundle.journal.upsertDay(dayB, <JournalEntry>[
      const JournalEntry(id: 'random_b', time: '10:00', text: 'Anı B'),
    ]);
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    final JournalBloc bloc = BlocProvider.of<JournalBloc>(
      tester.element(find.byType(HomeDeck)),
    );
    await tester.tap(find.byKey(const Key('composer_dice')));
    await tester.pumpAndSettle();
    final String first = bloc.state.selectedDateKey;
    expect(first, anyOf(dayA, dayB));

    await tester.tap(find.byKey(const Key('composer_dice')));
    await tester.pumpAndSettle();
    final String second = bloc.state.selectedDateKey;
    expect(second, anyOf(dayA, dayB));
    expect(second, isNot(first));
  });

  testWidgets('kayıt yokken rastgele anı bilgi toast ı gösterir', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    const String draft = 'Boş depoda korunan taslak';
    await tester.enterText(find.byKey(const Key('composer_input')), draft);
    final JournalBloc bloc = BlocProvider.of<JournalBloc>(
      tester.element(find.byType(HomeDeck)),
    );

    await tester.tap(find.byKey(const Key('composer_dice')));
    await tester.pumpAndSettle();

    expect(find.text('Henüz anı yok'), findsOneWidget);
    expect(bloc.state.selectedDateKey, JournalDateUtils.todayKey());
    final TextField input = tester.widget<TextField>(
      find.byKey(const Key('composer_input')),
    );
    expect(input.controller!.text, draft);
    // Toast zamanlayıcısını boşalt.
    await tester.pump(const Duration(seconds: 3));
  });
}
