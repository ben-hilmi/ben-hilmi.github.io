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
    expect(card.top - top.bottom, 28);
    expect(dock.top - card.bottom, 22);
    expect(previousYear.dy, (top.bottom + card.top) / 2);
    expect(nextYear.dy, (card.bottom + dock.top) / 2);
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
        .first
        .opacity;

    for (final Offset delta in [const Offset(-130, 0), const Offset(0, -36)]) {
      expect(settings.hitTestable(), findsOneWidget);
      expect(menu.hitTestable(), findsOneWidget);
      final pointer = await tester.startGesture(tester.getCenter(stage));
      await pointer.moveBy(delta);
      await tester.pump();

      final bool horizontal = delta.dx != 0;
      for (final String key in ['deck_prev_year', 'deck_next_year']) {
        expect(opacity(key), horizontal ? 0 : 1);
      }
      for (final String key in [
        'deck_ghost_previous_day',
        'deck_ghost_next_day',
      ]) {
        expect(opacity(key), horizontal ? greaterThan(0) : 0);
      }
      expect(settings.hitTestable(), findsNothing);
      expect(menu.hitTestable(), findsNothing);
      expect(todayButton.hitTestable(), findsNothing);
      expect(
        tester.getCenter(nextYear).dy,
        closeTo(yearAtRest + delta.dy * .06, .1),
      );

      await pointer.up();
      await tester.pumpAndSettle(const Duration(milliseconds: 20));
      expect(settings.hitTestable(), findsNothing);
      expect(menu.hitTestable(), findsNothing);
      await tester.pump(const Duration(milliseconds: 450));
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
