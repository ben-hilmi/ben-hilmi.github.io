// A7 — launcher varlıklarının piksel düzeyinde doğrulaması.
// `image` paketi `pdf` üzerinden zaten kilitli; doğrudan dev bağımlılığı
// eklemeden test tarafında okunur.
//
// ignore_for_file: depend_on_referenced_packages

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

const Map<String, int> _kDensities = <String, int>{
  'mdpi': 48,
  'hdpi': 72,
  'xhdpi': 96,
  'xxhdpi': 144,
  'xxxhdpi': 192,
};

String _path(String density, String name) =>
    'android/app/src/main/res/mipmap-$density/$name';

img.Image _decode(String density, String name) =>
    img.decodeImage(File(_path(density, name)).readAsBytesSync())!;

void main() {
  group('A7 — adaptive launcher ikonu', () {
    test('foreground opak kare taşımıyor, köşeleri şeffaf', () {
      final img.Image foreground = _decode(
        'mdpi',
        'ic_launcher_foreground.png',
      );
      expect(foreground.width, 108);
      expect(foreground.height, 108);
      expect(foreground.getPixel(0, 0).a, 0);
      expect(foreground.getPixel(107, 107).a, 0);

      int clear = 0;
      int glyph = 0;
      for (int y = 0; y < foreground.height; y++) {
        for (int x = 0; x < foreground.width; x++) {
          final int alpha = foreground.getPixel(x, y).a.toInt();
          if (alpha == 0) {
            clear++;
          } else if (alpha == 255) {
            glyph++;
          }
        }
      }
      // Eski varlıkta kare ~%43 opaktı; şimdi yalnızca kitap simgesi kalmalı.
      expect(clear / (108 * 108), greaterThan(0.8));
      expect(glyph, greaterThan(100));
    });

    test('background yalnızca XML\'deki tek renkten geliyor', () {
      for (final String name in <String>[
        'ic_launcher.xml',
        'ic_launcher_round.xml',
      ]) {
        final String text = File(
          'android/app/src/main/res/mipmap-anydpi-v26/$name',
        ).readAsStringSync();
        expect(text, contains('@color/ic_launcher_background'));
        expect(text, contains('@mipmap/ic_launcher_foreground'));
        expect(text, isNot(contains('@mipmap/ic_launcher.png')));
      }
    });
  });

  group('A7 — legacy launcher ikonu', () {
    test('round dosyası gerçek daire, kare dosyasından farklı', () {
      final img.Image square = _decode('mdpi', 'ic_launcher.png');
      final img.Image round = _decode('mdpi', 'ic_launcher_round.png');
      expect(square.getPixel(0, 0).a, 255);
      expect(round.getPixel(0, 0).a, 0);
      expect(round.getPixel(47, 47).a, 0);
      expect(round.getPixel(24, 24).a, 255);

      final String squareHash = File(_path('mdpi', 'ic_launcher.png'))
          .readAsBytesSync()
          .toString();
      final String roundHash = File(_path('mdpi', 'ic_launcher_round.png'))
          .readAsBytesSync()
          .toString();
      expect(squareHash, isNot(roundHash));
    });

    test('bütün yoğunluklarda beklenen boyutlar korunuyor', () {
      for (final MapEntry<String, int> entry in _kDensities.entries) {
        expect(_decode(entry.key, 'ic_launcher.png').width, entry.value);
        expect(_decode(entry.key, 'ic_launcher_round.png').width, entry.value);
        expect(
          _decode(entry.key, 'ic_launcher_foreground.png').width,
          (entry.value * 2.25).round(),
        );
      }
    });
  });
}
