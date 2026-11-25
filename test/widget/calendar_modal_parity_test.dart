import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/presentation/modals/calendar_modal.dart';

/// Vite `CalendarModal.jsx` / `CalendarCells.jsx` / `CalendarYearPicker.jsx`
/// davranış paritesi: kaydırma sözleşmesi, yıl ızgarası, göstergeler
/// ve PDF durumları. 25.11.2026: dikey yıl kaydırması ve `calendarHint`
/// kaldırıldı; yıl yalnızca ay başlığındaki seçiciden değişir.
void main() {
  Future<void> pumpModal(
    WidgetTester tester, {
    String language = 'en',
    double width = 420,
    String selectedDateKey = '2026-06-15',
    bool embedded = false,
    JournalEntries entries = const <String, List<JournalEntry>>{},
    void Function(String key)? onSelected,
    Future<void> Function(String monthPrefix)? onExportPdf,
    String? pdfError,
    DateTime Function()? now,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: CalendarModal(
                selectedDateKey: selectedDateKey,
                tokens: AppThemes.midnight,
                language: language,
                embedded: embedded,
                entries: entries,
                onSelected: onSelected ?? (String key) {},
                onExportPdf: onExportPdf,
                pdfError: pdfError,
                now: now,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> swipeGrid(
    WidgetTester tester,
    Offset delta, {
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) async {
    final Offset start = tester.getCenter(
      find.byKey(const Key('calendar_month_grid')),
    );
    final TestGesture gesture = await tester.startGesture(start, kind: kind);
    await gesture.moveTo(start + delta);
    await gesture.up();
    await tester.pumpAndSettle();
  }

  group('kaydırma sözleşmesi', () {
    testWidgets('dokunma: 38 px üzeri yatay kaydırma ayı değiştirir', (
      WidgetTester tester,
    ) async {
      await pumpModal(tester);
      expect(find.text('June 2026'), findsOneWidget);

      // 60 > 38 ve 60 > 10 * 1.2 → sol: sonraki ay.
      await swipeGrid(tester, const Offset(-60, 10));
      expect(find.text('July 2026'), findsOneWidget);
    });

    testWidgets(
      'dokunma: eşik altı ve çapraz eksin baskın olduğu kaydırma yok sayılır',
      (WidgetTester tester) async {
        await pumpModal(tester);

        await swipeGrid(tester, const Offset(-35, 0));
        expect(find.text('June 2026'), findsOneWidget);

        // absX 50 > 38 olsa bile absY 50 > absX * 1.2 değil; yatay eksen
        // baskın olmadığı için ay değişmez.
        await swipeGrid(tester, const Offset(50, -50));
        expect(find.text('June 2026'), findsOneWidget);
      },
    );

    testWidgets('dokunma: dikey kaydırma hiçbir şeyi değiştirmez', (
      WidgetTester tester,
    ) async {
      await pumpModal(tester);

      // 25.11.2026: dikey yıl kaydırması kaldırıldı; yıl yalnızca ay
      // başlığındaki seçimden değişir.
      await swipeGrid(tester, const Offset(8, -70));
      expect(find.text('June 2026'), findsOneWidget);

      await swipeGrid(tester, const Offset(8, 70));
      expect(find.text('June 2026'), findsOneWidget);
    });

    testWidgets('fare: 40 px eşiği kullanılır', (WidgetTester tester) async {
      await pumpModal(tester);

      // 39 > 38 (dokunma eşiği) ama fare için 40 değil.
      await swipeGrid(
        tester,
        const Offset(-39, 0),
        kind: PointerDeviceKind.mouse,
      );
      expect(find.text('June 2026'), findsOneWidget);

      await swipeGrid(
        tester,
        const Offset(-44, 0),
        kind: PointerDeviceKind.mouse,
      );
      expect(find.text('July 2026'), findsOneWidget);
    });

    testWidgets('800 ms üzeri hareket kaydırma sayılmaz', (
      WidgetTester tester,
    ) async {
      DateTime current = DateTime(2026, 6, 15, 12);
      await pumpModal(tester, now: () => current);
      final Offset start = tester.getCenter(
        find.byKey(const Key('calendar_month_grid')),
      );
      final TestGesture gesture = await tester.startGesture(start);

      current = current.add(const Duration(milliseconds: 820));
      await gesture.moveTo(start + const Offset(-70, 0));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('June 2026'), findsOneWidget);
    });

    testWidgets('kaydırmadan sonraki 220 ms gün dokunuşu bastırılır', (
      WidgetTester tester,
    ) async {
      final List<String> picked = <String>[];
      DateTime current = DateTime(2026, 6, 15, 12);
      await pumpModal(tester, onSelected: picked.add, now: () => current);

      final Offset start = tester.getCenter(
        find.byKey(const Key('calendar_month_grid')),
      );
      final TestGesture gesture = await tester.startGesture(start);
      await gesture.moveTo(start + const Offset(-60, 0));
      await gesture.up();
      // Animasyonu tamamlamadan hemen dokun: 220 ms'lik baskılama sürüyor.
      await tester.pump();
      expect(find.text('July 2026'), findsOneWidget);

      await tester.tap(find.byKey(const Key('calendar_day_2026-07-10')));
      await tester.pump();
      expect(picked, isEmpty);

      // Süre dolduktan sonra aynı gün seçilebilir.
      current = current.add(const Duration(milliseconds: 240));
      await tester.pump();
      await tester.tap(find.byKey(const Key('calendar_day_2026-07-10')));
      await tester.pump();
      expect(picked, <String>['2026-07-10']);
    });
  });

  testWidgets('modal modda ay başlığı chevronu görünür ve yıl seçiciyi açar', (
    WidgetTester tester,
  ) async {
    await pumpModal(tester);

    // Modal (embedded=false): chevron artık da görünür ve tıklanabilirliği
    // görsel olarak işaretler; ipucu metni kaldırıldı.
    expect(find.byKey(const Key('calendar_title_chevron')), findsOneWidget);
    expect(find.byKey(const Key('calendar_nav_hint')), findsNothing);

    await tester.tap(find.byKey(const Key('calendar_month_title')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('calendar_year_grid')), findsOneWidget);
    expect(find.byKey(const Key('calendar_back_to_month')), findsOneWidget);
  });

  testWidgets('gömülü panelde chevron görünür, ipucu ve kapatma yoktur', (
    WidgetTester tester,
  ) async {
    // Gömülü mod ayrı testte: pumpWidget aynı tipte ağaçta State'i
    // yeniden kullandığı için yıl seçici durumu testler arasında taşınır.
    await pumpModal(tester, embedded: true);

    expect(find.byKey(const Key('calendar_title_chevron')), findsOneWidget);
    expect(find.byKey(const Key('calendar_nav_hint')), findsNothing);
    expect(find.byKey(const Key('calendar_close')), findsNothing);
  });

  testWidgets('yıl seçici 4 kolonlu; seçili ve bu yıl ayrı vurgulanır', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final int currentYear = DateTime.now().year;
    // Aynı 12 yıllık blokta kalan, ama seçili olmayan bir yıl.
    final int blockStart = (currentYear ~/ 12) * 12;
    final int selectedYear = currentYear == blockStart
        ? currentYear + 1
        : currentYear - 1;
    await pumpModal(tester, selectedDateKey: '$selectedYear-06-15');

    await tester.tap(find.byKey(const Key('calendar_month_title')));
    await tester.pumpAndSettle();

    final GridView grid = tester.widget<GridView>(
      find.byKey(const Key('calendar_year_grid')),
    );
    final SliverGridDelegateWithFixedCrossAxisCount delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 4);

    expect(find.bySemanticsLabel('$currentYear, This year'), findsOneWidget);
    expect(find.bySemanticsLabel('$selectedYear, Selected'), findsOneWidget);

    final BoxDecoration currentDecoration =
        tester
                .widget<Container>(
                  find.byKey(Key('calendar_year_cell_$currentYear')),
                )
                .decoration!
            as BoxDecoration;
    final BoxDecoration selectedDecoration =
        tester
                .widget<Container>(
                  find.byKey(Key('calendar_year_cell_$selectedYear')),
                )
                .decoration!
            as BoxDecoration;
    expect(currentDecoration.color, isNot(selectedDecoration.color));
    expect(
      (currentDecoration.border! as Border).top.color,
      isNot((selectedDecoration.border! as Border).top.color),
    );

    await tester.tap(find.byKey(Key('calendar_year_$currentYear')));
    await tester.pumpAndSettle();
    expect(find.text('June $currentYear'), findsOneWidget);
    handle.dispose();
  });

  testWidgets(
    'hücreler 44 dp dokunma hedefi, radius 14; not/foto göstergeleri ve ARIA',
    (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      JournalEntry note(String id, {String? image}) =>
          JournalEntry(id: id, time: '10:00', text: 'not', image: image);
      await pumpModal(
        tester,
        selectedDateKey: '2026-06-01',
        entries: <String, List<JournalEntry>>{
          '2026-06-03': <JournalEntry>[note('a')],
          '2026-06-04': <JournalEntry>[
            note('b'),
            note('c', image: 'photo.jpg'),
          ],
          '2026-06-05': <JournalEntry>[
            note('d'),
            note('e'),
            note('f'),
            note('g'),
          ],
        },
      );

      final Container cell = tester.widget<Container>(
        find.byKey(const Key('calendar_cell_2026-06-03')),
      );
      expect(cell.constraints?.minHeight, MemoriaGeometry.minimumTouchTarget);
      expect(
        cell.decoration,
        isA<BoxDecoration>()
            .having(
              (BoxDecoration d) => d.borderRadius,
              'borderRadius',
              BorderRadius.circular(14),
            )
            .having((BoxDecoration d) => d.border, 'border', isA<Border>()),
      );

      expect(
        find.byKey(const Key('calendar_indicator_one_2026-06-03')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('calendar_indicator_two_0_2026-06-04')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('calendar_indicator_two_1_2026-06-04')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('calendar_indicator_many_2026-06-05')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('calendar_photo_badge_2026-06-04')),
        findsOneWidget,
      );

      expect(find.bySemanticsLabel('3, June, 2026, 1 memory'), findsOneWidget);
      expect(
        find.bySemanticsLabel('4, June, 2026, 2 memories, Memory with photo'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('5, June, 2026, 4 memories'),
        findsOneWidget,
      );
      handle.dispose();
    },
  );

  testWidgets('dar takvimde alt işlemler tam etiketle iki satıra yerleşir', (
    WidgetTester tester,
  ) async {
    await pumpModal(tester, width: 294, onExportPdf: (String _) async {});
    final Finder summary = find.byKey(const Key('calendar_month_summary'));
    final Finder pdf = find.byKey(const Key('calendar_pdf_export'));
    final Finder today = find.byKey(const Key('calendar_today'));
    expect(tester.getCenter(pdf).dy, closeTo(tester.getCenter(summary).dy, 1));
    expect(
      tester.getTopLeft(today).dy,
      greaterThan(tester.getBottomLeft(pdf).dy),
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('calendar_pdf_button_label')))
          .overflow,
      isNot(TextOverflow.ellipsis),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('PDF callback verilmezse alt satır iki butonlu kalır', (
    WidgetTester tester,
  ) async {
    await pumpModal(tester);

    expect(find.byKey(const Key('calendar_pdf_export')), findsNothing);
    expect(find.byKey(const Key('calendar_month_summary')), findsOneWidget);
    expect(find.byKey(const Key('calendar_today')), findsOneWidget);
  });

  testWidgets('PDF callback: bekleyen durum, meşgul etiketi ve semantik', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final Completer<void> completer = Completer<void>();
    await pumpModal(
      tester,
      onExportPdf: (String monthPrefix) => completer.future,
    );

    expect(find.byKey(const Key('calendar_pdf_export')), findsOneWidget);
    expect(find.text('Download Jun (PDF)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('calendar_pdf_export')));
    // ProgressIndicator sonsuz animasyon olduğu için pumpAndSettle kullanılmaz.
    await tester.pump();

    expect(find.byKey(const Key('calendar_pdf_status')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar_pdf_status')),
        matching: find.text('Preparing PDF...'),
      ),
      findsOneWidget,
    );
    expect(find.text('Preparing PDF...'), findsNWidgets(2)); // buton + durum
    final Iterable<Semantics> semantics = tester.widgetList<Semantics>(
      find.ancestor(
        of: find.byKey(const Key('calendar_pdf_status_text')),
        matching: find.byType(Semantics),
      ),
    );
    expect(
      semantics.any(
        (Semantics node) =>
            node.properties.label == 'Preparing PDF...' &&
            node.properties.liveRegion == true,
      ),
      isTrue,
    );

    completer.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('calendar_pdf_status')), findsNothing);
    expect(find.text('Download Jun (PDF)'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('PDF callback hata fırlatırsa uyarı semantiği gösterilir', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pumpModal(
      tester,
      onExportPdf: (String monthPrefix) async =>
          throw StateError('export failed'),
    );

    await tester.tap(find.byKey(const Key('calendar_pdf_export')));
    await tester.pumpAndSettle();

    const String message = "Couldn't create the PDF. Please try again.";
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar_pdf_status')),
        matching: find.text(message),
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(message), findsWidgets);
    expect(find.byKey(const Key('calendar_pdf_export')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('pdfError parametresi hata mesajını geçersiz kılar', (
    WidgetTester tester,
  ) async {
    final Completer<void> completer = Completer<void>();
    await pumpModal(
      tester,
      onExportPdf: (String monthPrefix) => completer.future,
      pdfError: 'Custom PDF failure',
    );

    await tester.tap(find.byKey(const Key('calendar_pdf_export')));
    await tester.pump();
    completer.complete();
    await tester.pumpAndSettle();

    expect(find.text('Custom PDF failure'), findsOneWidget);
  });
}
