import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// Golden piksellerini sessizce değiştirebilecek font swap'lerini engeller.
/// P5 sonrası arayüz ikonları Material ikon ailesindedir; özel ikon fontu
/// geri gelirse goldenlar ve ikon dili sessizce ayrışır.
void main() {
  const String outfitPath = 'assets/fonts/Outfit-Variable.ttf';
  const String outfitHash =
      'fc7287273e66929776e2ba54f144fe699080bec29f61bf649d70d871468aeade';
  const List<String> removedFonts = <String>[
    'assets/fonts/MaterialSymbolsRounded-Navigation.ttf',
    'assets/fonts/material-symbols-rounded-LICENSE.txt',
  ];

  test('golden fontu beklenen SHA-256 değerinde', () {
    final File file = File(outfitPath);
    expect(file.existsSync(), isTrue, reason: outfitPath);
    expect(
      sha256.convert(file.readAsBytesSync()).toString(),
      outfitHash,
      reason: outfitPath,
    );
  });

  test('özel ikon fontu geri gelmedi', () {
    for (final String path in removedFonts) {
      expect(File(path).existsSync(), isFalse, reason: path);
    }
  });
}
