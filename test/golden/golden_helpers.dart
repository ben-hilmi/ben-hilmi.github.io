import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/design_tokens.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/error/global_error_handler.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/presentation/widgets/composer_bar.dart';
import 'package:memoria_flutter/presentation/widgets/day_card.dart';

/// Golden testler için sabit görünüm.
///
/// - `Ahem`: platformlar arası aynı glyph'leri üretir (flutter_test paketi
///   bu fontu test ortamında otomatik yükler).
/// - İkonlar Material ikon fontundan gelir; özel ikon fontu yoktur (P5).
/// - `TextScaler.noScaling`: cihaz yazı boyutu ayarından etkilenmez.
/// - Sabit fiziksel boyut ve `devicePixelRatio = 1`: piksel piksel aynı çıktı.
///
/// Not: Golden PNG'ler CI ile aynı toolchain'de (Flutter 3.50.1,
/// ubuntu-24.04) doğrulanır. Piksel farkı oluştuğunda
/// `flutter test --update-goldens test/golden` ile yenileyin; yalnızca kasıtlı
/// UI değişikliklerini commit'leyin.
Future<void> pumpGolden(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(400, 780),
  ThemeTokens? tokens,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final ThemeData base = tokens?.toThemeData() ?? ThemeData();
  final ThemeData themed = base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Ahem'),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Ahem'),
  );

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: themed,
      builder: (BuildContext context, Widget? widget) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.noScaling, disableAnimations: true),
        child: widget ?? const SizedBox.shrink(),
      ),
      home: Scaffold(backgroundColor: tokens?.appBg, body: child),
    ),
  );
  await tester.pumpAndSettle();
}

/// 6 tema için ortak gösterim: bir gün kartı + composer.
Widget themedShowcase(ThemeTokens tokens) {
  return SingleChildScrollView(
    key: const Key('golden_showcase'),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 360,
            child: DayCard(
              isFocused: true,
              onCalendar: () {},
              onSearch: () {},
              onSettings: () {},
              dateKey: '2026-11-19',
              entries: const <JournalEntry>[
                JournalEntry(
                  id: 'g1',
                  time: '09:30',
                  text: 'Golden test notu',
                  color: 'yellow',
                ),
                JournalEntry(
                  id: 'g2',
                  time: '14:15',
                  text: 'İkinci not',
                  color: 'blue',
                ),
              ],
              tokens: tokens,
              language: 'tr',
            ),
          ),
          const SizedBox(height: MemoriaSpacing.md),
          ComposerBar(
            tokens: tokens,
            onSubmit: (_) {},
            hint: const AppStrings('tr').composerHint,
            autoFocus: false,
          ),
        ],
      ),
    ),
  );
}

/// Tam ekran günlük akışı: gerçek üst navigasyon, gün kartı ve composer.
/// Yıl `DateTime.now().year` üzerinden kurulur; böylece yıl rozeti takvim
/// ilerledikçe golden'i bozmaz.
Widget fullScreenJournalFlow(ThemeTokens tokens) {
  return Column(
    key: const Key('flow_journal'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      HeaderNavigation(
        date: DateTime(DateTime.now().year, 11, 19),
        tokens: tokens,
        language: 'tr',
        isFocused: true,
      ),
      Expanded(
        child: DayCard(
          isFocused: true,
          onCalendar: () {},
          onSearch: () {},
          onSettings: () {},
          dateKey: '2026-11-19',
          entries: const <JournalEntry>[
            JournalEntry(
              id: 'g1',
              time: '09:30',
              text: 'Golden test notu',
              color: 'yellow',
            ),
            JournalEntry(
              id: 'g2',
              time: '14:15',
              text: 'İkinci not',
              color: 'blue',
            ),
          ],
          tokens: tokens,
          language: 'tr',
        ),
      ),
      ComposerBar(
        tokens: tokens,
        onSubmit: (_) {},
        hint: const AppStrings('tr').composerHint,
        autoFocus: false,
      ),
    ],
  );
}

/// Çöküş ekranı golden'i için sabit rapor.
CrashReport goldenCrashReport() => CrashReport(
  message: 'StateError: golden test',
  stack: 'at day_card.dart:42\nat home_deck.dart:118',
  timestamp: DateTime(2026, 11, 19, 9, 30),
);
