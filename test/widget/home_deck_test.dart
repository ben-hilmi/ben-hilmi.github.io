import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/core/utils/date_utils.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/domain/services/pdf_export_service.dart';
import 'package:memoria_flutter/presentation/blocs/journal/journal_bloc.dart';
import 'package:memoria_flutter/presentation/screens/home_deck.dart';
import 'package:memoria_flutter/presentation/utils/deck_card_motion.dart';

import '../helpers/faz3_app.dart';

class _StubPdfExport implements PdfExportService {
  const _StubPdfExport(this.result);

  final bool result;

  @override
  Future<bool> exportMonth(PdfExportRequest request) async => result;
}

void main() {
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

  testWidgets('ayarlar ekranından tema değiştirilir', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme_light')));
    await tester.pumpAndSettle();

    expect(bundle.theme.current.id, 'light');
    expect(await bundle.preferences.read('diary_theme'), 'light');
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

    await tester.drag(find.byType(PageView), const Offset(0, -160));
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

    await tester.drag(find.byType(PageView), const Offset(0, 160));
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

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();

    final DateTime after = JournalDateUtils.parse(bloc.state.selectedDateKey);
    expect(after, JournalDateUtils.addDays(before, 1));
  });

  testWidgets('kart parmağı izler, tarih bırakılmadan değişmez', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();
    final Finder deck = find.byType(PageView);
    final JournalBloc bloc = tester.element(deck).read<JournalBloc>();
    final String selected = bloc.state.selectedDateKey;
    final PageController controller = tester.widget<PageView>(deck).controller!;
    final double initialPixels = controller.position.pixels;
    final Offset center = tester.getCenter(deck);

    final TestGesture vertical = await tester.startGesture(center);
    await vertical.moveBy(const Offset(0, -36));
    await tester.pump();
    final Finder yearMotion = find.byKey(Key('deck_year_motion_$selected'));
    expect(
      tester.widget<Transform>(yearMotion).transform.getTranslation().y,
      -36,
    );
    expect(bloc.state.selectedDateKey, selected);
    await vertical.up();
    await tester.pumpAndSettle();
    expect(
      tester.widget<Transform>(yearMotion).transform.getTranslation().y,
      0,
    );
    expect(bloc.state.selectedDateKey, selected);

    final TestGesture horizontal = await tester.startGesture(center);
    await horizontal.moveBy(const Offset(36, 0));
    await tester.pump();
    expect(controller.position.pixels, closeTo(initialPixels - 36, 1));
    expect(bloc.state.selectedDateKey, selected);
    await horizontal.up();
    await tester.pumpAndSettle();
    expect(controller.position.pixels, closeTo(initialPixels, 1));
    expect(bloc.state.selectedDateKey, selected);

    final TestGesture nextDay = await tester.startGesture(center);
    await nextDay.moveBy(const Offset(-76, 0));
    await tester.pump();
    expect(controller.position.pixels, closeTo(initialPixels + 76, 1));
    expect(bloc.state.selectedDateKey, selected);
    await nextDay.up();
    await tester.pumpAndSettle();
    expect(
      bloc.state.selectedDateKey,
      JournalDateUtils.key(
        JournalDateUtils.addDays(JournalDateUtils.parse(selected), 1),
      ),
    );
  });

  testWidgets('yatay destede komşu kartlar derinlik ve boşluk kazanır', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    final Finder deck = find.byType(PageView);
    final JournalBloc bloc = tester.element(deck).read<JournalBloc>();
    final PageController controller = tester.widget<PageView>(deck).controller!;
    final DateTime parsed = JournalDateUtils.parse(bloc.state.selectedDateKey);
    final String prevKey = JournalDateUtils.key(
      JournalDateUtils.addDays(parsed, -1),
    );
    final String nextKey = JournalDateUtils.key(
      JournalDateUtils.addDays(parsed, 1),
    );
    final Finder focused = find.byKey(
      Key('deck_year_motion_${bloc.state.selectedDateKey}'),
    );
    final Finder previous = find.byKey(Key('deck_year_motion_$prevKey'));
    final Finder next = find.byKey(Key('deck_year_motion_$nextKey'));

    expect(tester.widget<Transform>(focused).transform.getTranslation().x, 0);
    expect(
      tester.widget<Transform>(previous).transform.getTranslation().x,
      closeTo(-DeckCardMotion.neighborGap, 1),
    );
    expect(
      tester.widget<Transform>(next).transform.getTranslation().x,
      closeTo(DeckCardMotion.neighborGap, 1),
    );
    expect(
      tester
          .widget<Transform>(find.byKey(Key('deck_card_scale_$nextKey')))
          .transform[0],
      closeTo(DeckCardMotion.neighborScale, 0.001),
    );
    expect(
      tester
          .widget<Opacity>(find.byKey(Key('deck_card_opacity_$nextKey')))
          .opacity,
      closeTo(DeckCardMotion.neighborOpacity, 0.001),
    );

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(deck),
    );
    await gesture.moveBy(const Offset(-36, 0));
    await tester.pump();

    final double page = controller.page!;
    final int index = page.round();
    final double expectedNextDx = DeckCardMotion.forCard(
      index: index + 1,
      page: page,
      yearDy: 0,
    ).dx;
    expect(expectedNextDx, lessThan(DeckCardMotion.neighborGap));
    expect(expectedNextDx, greaterThan(0));
    expect(tester.widget<Transform>(focused).transform.getTranslation().x, 0);
    expect(
      tester.widget<Transform>(next).transform.getTranslation().x,
      closeTo(expectedNextDx, 1),
    );

    await gesture.up();
    await tester.pumpAndSettle();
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

    await tester.drag(find.byType(PageView), const Offset(0, -160));
    await tester.pumpAndSettle();

    expect(bloc.state.selectedDateKey, before);
  });

  testWidgets(
    'dikey önizlemede tüm kartlar birlikte taşınır, yıl etiketleri paralaks yapar',
    (WidgetTester tester) async {
      final Faz3AppBundle bundle = buildFaz3App();
      await tester.pumpWidget(bundle.app);
      await tester.pumpAndSettle();

      final JournalBloc bloc = BlocProvider.of<JournalBloc>(
        tester.element(find.byType(HomeDeck)),
      );
      final String before = bloc.state.selectedDateKey;
      final DateTime parsed = JournalDateUtils.parse(before);
      final String prevKey = JournalDateUtils.key(
        JournalDateUtils.addDays(parsed, -1),
      );
      final String nextKey = JournalDateUtils.key(
        JournalDateUtils.addDays(parsed, 1),
      );
      final Finder focusedMotion = find.byKey(Key('deck_year_motion_$before'));
      final Finder previousMotion = find.byKey(
        Key('deck_year_motion_$prevKey'),
      );
      final Finder nextMotion = find.byKey(Key('deck_year_motion_$nextKey'));
      final Offset previousGhost = tester.getTopLeft(
        find.byKey(const Key('deck_ghost_previous_day')),
      );
      final Offset nextGhost = tester.getTopLeft(
        find.byKey(const Key('deck_ghost_next_day')),
      );
      final Offset previousYear = tester.getTopLeft(
        find.byKey(const Key('deck_prev_year')),
      );
      final Offset nextYear = tester.getTopLeft(
        find.byKey(const Key('deck_next_year')),
      );

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.byType(PageView)),
      );
      await gesture.moveBy(const Offset(0, -60));
      await tester.pump();

      // React `cardStyle`: dikey delta tüm rollere aynı uygulanır.
      expect(
        tester.widget<Transform>(focusedMotion).transform.getTranslation().y,
        -60,
      );
      expect(
        tester.widget<Transform>(previousMotion).transform.getTranslation().y,
        -60,
      );
      expect(
        tester.widget<Transform>(nextMotion).transform.getTranslation().y,
        -60,
      );
      // Gün göstergeleri kart destesine bağlı değildir; sabit kalır.
      expect(
        tester.getTopLeft(find.byKey(const Key('deck_ghost_previous_day'))),
        previousGhost,
      );
      expect(
        tester.getTopLeft(find.byKey(const Key('deck_ghost_next_day'))),
        nextGhost,
      );
      // Hayalet yıllar daha yavaş hareket ederek derinlik hissi verir.
      final double yearShift = -60 * DeckCardMotion.yearGhostParallax;
      expect(
        tester.getTopLeft(find.byKey(const Key('deck_prev_year'))).dy,
        closeTo(previousYear.dy + yearShift, 1),
      );
      expect(
        tester.getTopLeft(find.byKey(const Key('deck_next_year'))).dy,
        closeTo(nextYear.dy + yearShift, 1),
      );

      await gesture.up();
      await tester.pumpAndSettle();

      expect(
        bloc.state.selectedDateKey,
        JournalDateUtils.key(JournalDateUtils.addYears(parsed, 1)),
      );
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
