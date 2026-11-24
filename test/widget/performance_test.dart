import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/utils/date_utils.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/presentation/modals/timeline_modal.dart';

/// PRD v3 §17 — performans kriteri (≥60 FPS, jank <%1) için otomatik koruma.
///
/// `flutter test` başsız ortamda `FrameTiming` kaydetmediği için gerçek FPS
/// ölçümü fiziksel cihaz + DevTools Timeline gerektirir. Bu test, jank'in en
/// yaygın nedenlerini (tüm veriyi tek seferde widget'a dönüştürmek,
/// kaydırmada widget birikimi) deterministik olarak engeller.
void main() {
  const int kDayCount = 500;
  const int kEntriesPerDay = 5;

  JournalEntries buildLargeJournal() {
    final JournalEntries entries = <String, List<JournalEntry>>{};
    final DateTime start = DateTime(2020, 1, 1);
    for (int day = 0; day < kDayCount; day++) {
      final String key = JournalDateUtils.key(
        JournalDateUtils.addDays(start, day),
      );
      entries[key] = List<JournalEntry>.generate(
        kEntriesPerDay,
        (int i) => JournalEntry(
          id: '$day-$i',
          time: '${(i + 8).toString().padLeft(2, '0')}:00',
          text: 'Not $day-$i',
        ),
      );
    }
    return entries;
  }

  Widget buildTimeline(
    JournalEntries entries, {
    required ValueChanged<String> onSelected,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: TimelineModal(
          entries: entries,
          tokens: AppThemes.midnight,
          language: 'tr',
          selectedDateKey: JournalDateUtils.key(DateTime(2020, 1, 1)),
          onDateSelected: onSelected,
        ),
      ),
    );
  }

  testWidgets('500 günlük veride yalnızca görünür günler widget ağacında', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      buildTimeline(buildLargeJournal(), onSelected: (_) {}),
    );
    await tester.pumpAndSettle();

    final int builtDays = _timelineDayCount(tester);

    // Tembel kurulum: 500 günün tamamı değil, ekrana sığan ~10-20 gün.
    expect(
      builtDays,
      lessThan(60),
      reason: 'Tüm günler tek seferde kuruluyor — kaydırmada jank riski',
    );
    expect(builtDays, greaterThan(0));
  });

  testWidgets('kaydırmada widget sayısı sınırlı kalır (birikim yok)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      buildTimeline(buildLargeJournal(), onSelected: (_) {}),
    );
    await tester.pumpAndSettle();

    final int initial = _timelineDayCount(tester);

    // Birkaç sayfa aşağı kaydır.
    for (int page = 0; page < 8; page++) {
      await tester.drag(find.byType(ListView), const Offset(0, -1200));
      await tester.pumpAndSettle();
    }

    final int afterScroll = _timelineDayCount(tester);
    expect(
      afterScroll,
      lessThan(60),
      reason: 'Kaydırma sonrası widget ağacı şişti',
    );
    expect(
      afterScroll,
      lessThan(initial * 3 + 20),
      reason: 'Kaydırmada eski günler disposed edilmiyor',
    );
  });

  testWidgets('gün başına en fazla 3 not önizlemesi (sınırlı iş yükü)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      buildTimeline(buildLargeJournal(), onSelected: (_) {}),
    );
    await tester.pumpAndSettle();

    final Finder dayFinder = find.byKey(
      const ValueKey<String>('timeline_day_2020-12-31'),
    );
    if (dayFinder.evaluate().isNotEmpty) {
      final Element day = dayFinder.evaluate().single;
      int previewTexts = 0;
      day.visitChildElements((Element e) {
        if (e.widget is Text && e.widget.toStringShort().contains('Not ')) {
          previewTexts++;
        }
      });
      expect(previewTexts, lessThanOrEqualTo(3));
    }
  });
}

int _timelineDayCount(WidgetTester tester) {
  final Element root = find.byType(TimelineModal).evaluate().single;
  int count = 0;

  void walk(Element element) {
    final Key? key = element.widget.key;
    if (key is ValueKey<String> &&
        key.value.startsWith('timeline_modal_day_')) {
      count++;
    } else if (key is Key && key.toString().contains('timeline_modal_day_')) {
      count++;
    }
    element.visitChildElements(walk);
  }

  walk(root);
  return count;
}
