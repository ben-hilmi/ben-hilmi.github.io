import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/navigation_symbols.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/error/global_error_handler.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/presentation/widgets/composer_bar.dart';
import 'package:memoria_flutter/presentation/widgets/day_card.dart';

Future<void>? _navigationFont;

/// Golden testler için sabit görünüm.
///
/// - `Ahem`: platformlar arası aynı glyph'leri üretir (flutter_test paketi
///   bu fontu test ortamında otomatik yükler).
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
  await tester.runAsync(() async {
    _navigationFont ??=
        (FontLoader(NavigationSymbols.fontFamily)..addFont(
              rootBundle.load(
                'assets/fonts/MaterialSymbolsRounded-Navigation.ttf',
              ),
            ))
            .load();
    try {
      await _navigationFont!;
    } on Object {
      // Başarısız font future'ı sonraki testleri zehirlemesin.
      _navigationFont = null;
      rethrow;
    }
  });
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
          const SizedBox(height: 16),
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

/// Çöküş ekranı golden'i için sabit rapor.
CrashReport goldenCrashReport() => CrashReport(
  message: 'StateError: golden test',
  stack: 'at day_card.dart:42\nat home_deck.dart:118',
  timestamp: DateTime(2026, 11, 19, 9, 30),
);
