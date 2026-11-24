import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/entry_accents.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/i18n/timeline_strings.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/presentation/modals/app_dialog.dart';
import 'package:memoria_flutter/presentation/modals/timeline_modal.dart';

/// Vite `TimelineModal.jsx` davranış testleri.
void main() {
  const String key = '2026-11-20';
  const String oldKey = '2026-10-31';
  const String oldYearKey = '2025-11-11';

  JournalEntry entry(String id, String text) =>
      JournalEntry(id: id, time: '09:30', text: text);

  Future<void> pumpModal(
    WidgetTester tester, {
    required JournalEntries entries,
    required ValueChanged<String> onDateSelected,
    required VoidCallback onClose,
    String language = 'tr',
    String selectedDateKey = '2026-11-15',
    Widget? Function(int groupIndex)? adBuilder,
    Size viewport = const Size(800, 3000),
  }) async {
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimelineModal(
            entries: entries,
            tokens: AppThemes.midnight,
            language: language,
            selectedDateKey: selectedDateKey,
            onDateSelected: onDateSelected,
            onClose: onClose,
            adBuilder: adBuilder,
          ),
        ),
      ),
    );
  }

  testWidgets('özette normal ve renkli notlar kendi yüzeylerini kullanır', (
    WidgetTester tester,
  ) async {
    await pumpModal(
      tester,
      entries: <String, List<JournalEntry>>{
        key: <JournalEntry>[
          entry('normal', 'Normal anı'),
          entry('colored', 'Renkli anı').copyWith(color: 'blue'),
        ],
      },
      onDateSelected: (_) {},
      onClose: () {},
    );

    Color? surface(String id) => tester
        .widgetList<Material>(
          find.ancestor(
            of: find.byKey(Key('timeline_modal_entry_$id')),
            matching: find.byType(Material),
          ),
        )
        .first
        .color;
    expect(surface('normal'), AppThemes.midnight.entryBg);
    expect(
      surface('colored'),
      EntryAccent.background('blue', AppThemes.midnight),
    );
  });

  testWidgets('yalnızca seçili ayın girdileri listelenir ve sayaç doğrudur', (
    WidgetTester tester,
  ) async {
    const TimelineStrings s = TimelineStrings('tr');
    final List<String> selected = <String>[];
    await pumpModal(
      tester,
      entries: <String, List<JournalEntry>>{
        key: <JournalEntry>[entry('a', 'Birinci'), entry('b', 'İkinci')],
        '2026-11-05': <JournalEntry>[entry('c', 'Üçüncü')],
        oldKey: <JournalEntry>[entry('d', 'Eski ay')],
        oldYearKey: <JournalEntry>[entry('e', 'Eski yıl')],
      },
      onDateSelected: selected.add,
      onClose: () {},
    );

    expect(find.byKey(const Key('timeline_modal_day_$key')), findsOneWidget);
    expect(
      find.byKey(const Key('timeline_modal_day_2026-11-05')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('timeline_modal_day_$oldKey')), findsNothing);
    expect(
      find.byKey(const Key('timeline_modal_day_$oldYearKey')),
      findsNothing,
    );
    expect(find.text('Eski ay'), findsNothing);
    expect(find.text('Eski yıl'), findsNothing);

    expect(
      find.text('${s.monthYearLabel(2026, 11)} · ${s.subtitle(3)}'),
      findsOneWidget,
    );
    expect(find.text(s.totalMemories(2)), findsOneWidget);
    expect(find.text(s.totalMemories(1)), findsOneWidget);

    // Günler azalan sırada: 20, 5'in üstünde.
    final double first = tester
        .getCenter(find.byKey(const Key('timeline_modal_day_$key')))
        .dy;
    final double second = tester
        .getCenter(find.byKey(const Key('timeline_modal_day_2026-11-05')))
        .dy;
    expect(first, lessThan(second));
  });

  testWidgets('girdi olmayan ayda boş durum gösterilir', (
    WidgetTester tester,
  ) async {
    const TimelineStrings s = TimelineStrings('tr');
    await pumpModal(
      tester,
      entries: <String, List<JournalEntry>>{
        oldKey: <JournalEntry>[entry('a', 'Eski ay')],
      },
      onDateSelected: (_) {},
      onClose: () {},
    );

    expect(find.byKey(const Key('timeline_modal_empty')), findsOneWidget);
    expect(find.text('🕰️'), findsOneWidget);
    expect(find.text(s.emptyText), findsOneWidget);
    expect(find.byKey(const Key('timeline_modal_list')), findsOneWidget);
    expect(find.textContaining(s.subtitle(0)), findsOneWidget);
  });

  testWidgets('entry ve gün dokunuşu tarihi seçer ardından kapatır', (
    WidgetTester tester,
  ) async {
    final List<String> selected = <String>[];
    int closed = 0;
    await pumpModal(
      tester,
      entries: <String, List<JournalEntry>>{
        key: <JournalEntry>[entry('a', 'Bir not')],
      },
      onDateSelected: selected.add,
      onClose: () => closed++,
    );

    await tester.tap(find.byKey(const Key('timeline_modal_entry_a')));
    await tester.pumpAndSettle();

    expect(selected, <String>[key]);
    expect(closed, 1);

    await tester.tap(find.byKey(const Key('timeline_modal_day_$key')));
    await tester.pumpAndSettle();

    expect(selected, <String>[key, key]);
    expect(closed, 2);
  });

  testWidgets('kapatma düğmesi varsayılan olarak Navigator.pop çağırır', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => ElevatedButton(
              key: const Key('open_timeline'),
              onPressed: () => showMemoriaDialog<void>(
                context: context,
                tokens: AppThemes.light,
                builder: (BuildContext dialogContext) => TimelineModal(
                  entries: const <String, List<JournalEntry>>{},
                  tokens: AppThemes.light,
                  language: 'en',
                  selectedDateKey: '2026-11-15',
                  onDateSelected: (_) {},
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open_timeline')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('timeline_modal')), findsOneWidget);

    await tester.tap(find.byKey(const Key('timeline_modal_close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('timeline_modal')), findsNothing);
  });

  testWidgets("4'ten az grupta reklam son grubun ardına eklenir", (
    WidgetTester tester,
  ) async {
    final List<int> called = <int>[];
    await pumpModal(
      tester,
      entries: <String, List<JournalEntry>>{
        '2026-11-20': <JournalEntry>[entry('a', 'A')],
        '2026-11-19': <JournalEntry>[entry('b', 'B')],
        '2026-11-18': <JournalEntry>[entry('c', 'C')],
      },
      onDateSelected: (_) {},
      onClose: () {},
      adBuilder: (int index) {
        called.add(index);
        return Text('ad-$index', key: Key('ad_$index'));
      },
    );

    expect(called, <int>[2]);
    expect(find.byKey(const Key('timeline_modal_ad_2')), findsOneWidget);
    expect(find.text('ad-2'), findsOneWidget);
    expect(find.byKey(const Key('timeline_modal_ad_0')), findsNothing);
  });

  testWidgets('4 ve daha fazla grupta her 4. grubun ardına reklam eklenir', (
    WidgetTester tester,
  ) async {
    final Map<String, List<JournalEntry>> entries =
        <String, List<JournalEntry>>{};
    for (int day = 1; day <= 8; day++) {
      entries['2026-11-${day.toString().padLeft(2, '0')}'] = <JournalEntry>[
        entry('e$day', 'not $day'),
      ];
    }
    final List<int> called = <int>[];
    await pumpModal(
      tester,
      entries: entries,
      onDateSelected: (_) {},
      onClose: () {},
      adBuilder: (int index) {
        called.add(index);
        return Text('ad-$index', key: Key('ad_$index'));
      },
    );

    expect(called, <int>[3, 7]);
    expect(find.byKey(const Key('timeline_modal_ad_3')), findsOneWidget);
    expect(find.byKey(const Key('timeline_modal_ad_7')), findsOneWidget);
    expect(find.byKey(const Key('timeline_modal_ad_2')), findsNothing);
    expect(find.byKey(const Key('timeline_modal_ad_4')), findsNothing);
  });

  testWidgets('adBuilder null döndürdüğünde reklam alanı oluşmaz', (
    WidgetTester tester,
  ) async {
    await pumpModal(
      tester,
      entries: <String, List<JournalEntry>>{
        key: <JournalEntry>[entry('a', 'A')],
        '2026-11-19': <JournalEntry>[entry('b', 'B')],
      },
      onDateSelected: (_) {},
      onClose: () {},
      adBuilder: (_) => null,
    );

    expect(find.byKey(const Key('timeline_modal_ad_1')), findsNothing);
    expect(find.byKey(const Key('timeline_modal_day_$key')), findsOneWidget);
  });

  testWidgets(
    'uzun gün listesi tembel kurulur; görünmeyen girdiler build edilmez',
    (WidgetTester tester) async {
      await pumpModal(
        tester,
        entries: <String, List<JournalEntry>>{
          '2026-11-28': List<JournalEntry>.generate(
            28,
            (int i) => entry('e${28 - i}', 'Not ${28 - i}'),
          ),
        },
        viewport: const Size(400, 600),
        onDateSelected: (_) {},
        onClose: () {},
      );
      await tester.pump();

      expect(find.byKey(const Key('timeline_modal_entry_e28')), findsOneWidget);
      expect(find.byKey(const Key('timeline_modal_entry_e1')), findsNothing);
    },
  );

  test('Vite başlık, alt başlık ve çoğul metinleri 7 dilde birebir', () {
    expect(const TimelineStrings('tr').title, 'Özet Akışı');
    expect(
      const TimelineStrings('tr').subtitle(3),
      'Toplam 3 anı listeleniyor',
    );

    const TimelineStrings en = TimelineStrings('en');
    expect(en.title, 'Summary Timeline');
    expect(en.subtitle(2), 'Total of 2 memories listed');
    expect(en.totalMemories(1), '1 memory');
    expect(en.totalMemories(2), '2 memories');

    expect(const TimelineStrings('de').title, 'Zeitleiste');
    expect(const TimelineStrings('de').totalMemories(1), '1 Erinnerung');
    expect(const TimelineStrings('de').totalMemories(2), '2 Erinnerungen');
    expect(const TimelineStrings('ja').subtitle(2), '合計 2 件の思い出');
    expect(const TimelineStrings('ko').subtitle(2), '총 2개의 추억');
    expect(const TimelineStrings('zh').subtitle(2), '共 2 条回忆');
    expect(const TimelineStrings('pt').totalMemories(1), '1 memória');
    expect(const TimelineStrings('pt').totalMemories(2), '2 memórias');

    expect(const TimelineStrings('tr').monthYearLabel(2026, 11), 'Kasım 2026');
    expect(
      const TimelineStrings('en').monthYearLabel(2026, 11),
      'November 2026',
    );
    expect(const TimelineStrings('ja').monthYearLabel(2026, 11), '2026年11月');
    expect(const TimelineStrings('ko').monthYearLabel(2026, 11), '2026년 11월');
    expect(const TimelineStrings('zh').monthYearLabel(2026, 11), '2026年11月');
    expect(
      const TimelineStrings('pt').monthYearLabel(2026, 11),
      'novembro de 2026',
    );

    for (final String lang in <String>[
      'tr',
      'en',
      'de',
      'ja',
      'ko',
      'zh',
      'pt',
    ]) {
      final TimelineStrings s = TimelineStrings(lang);
      expect(s.title, isNotEmpty);
      expect(s.subtitle(3).contains('3'), isTrue);
      expect(s.emptyText, isNotEmpty);
      expect(s.weekday(DateTime(2026, 11, 15)), isNotEmpty);
      expect(s.shortMonth(11), isNotEmpty);
    }
  });
}
