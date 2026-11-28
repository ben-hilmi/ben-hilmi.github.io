// T4 / T5 / P5 / P13 — arayüz ikonları tek Material ailesinde kalmalı.
// Emoji'ler yalnızca kullanıcı içeriğinde görünür; UI glyph'leri ikon
// fontundan gelir. Bu kapı temizlemeyi sessiz regresyona karşı korur.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Yorumlardaki açıklama emojileri ("Vite: 🕊️ 56px ...") ihlal sayılmaz.
String stripComments(String source) => source
    .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
    .replaceAll(RegExp(r'//[^\r\n]*'), '');

const List<String> _kForbiddenUiGlyphs = <String>[
  '✦',
  '✅',
  '🚀',
  '✨',
  '🕊',
  '🕰',
  '✏',
  'FeatherIcon',
  'FeatherPainter',
  'NavigationSymbols',
  'MemoriaMaterialSymbolsRounded',
  'MaterialSymbolsRounded-Navigation',
];

bool hasFlagEmoji(String source) =>
    source.runes.any((int rune) => rune >= 0x1F1E6 && rune <= 0x1F1FF);

void main() {
  test('lib arayüz kodu emoji / elle çizilen ikon taşımıyor', () {
    final List<String> offenders = <String>[];
    for (final File file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final String code = stripComments(file.readAsStringSync());
      for (final String glyph in _kForbiddenUiGlyphs) {
        if (code.contains(glyph)) offenders.add('${file.path}: $glyph');
      }
      if (hasFlagEmoji(code)) {
        offenders.add('${file.path}: region flag emoji');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'Arayüz ikonu Material ikon ailesinden gelmelidir:\n'
          '${offenders.join('\n')}',
    );
  });

  test('silinen FeatherIcon dosyası geri gelmedi', () {
    expect(
      File('lib/presentation/widgets/feather_icon.dart').existsSync(),
      isFalse,
    );
  });

  test('özel ikon fontu ve NavigationSymbols geri gelmedi', () {
    expect(
      File('lib/core/constants/navigation_symbols.dart').existsSync(),
      isFalse,
    );
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, isNot(contains('MemoriaMaterialSymbolsRounded')));
  });
}
