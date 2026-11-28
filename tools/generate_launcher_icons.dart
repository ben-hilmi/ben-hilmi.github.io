// A7 — Android launcher varlıklarını tek kaynaktan üretir.
//
// Kaynak: `mipmap-xxxhdpi/ic_launcher_foreground.png` (432×432). Bu dosya
// altın renkli kitap simgesini opak koyu bir kare üzerinde taşır; adaptive
// ikonda bu kare "ikinci bir background" gibi davranıp sistem maskesiyle
// kırpılıyordu. Üretici koyu kareyi alfa'ya çevirir, simgeyi korur ve
// yoğunluklara göre üç varlık yazar:
//
//   * `ic_launcher_foreground.png` — şeffaf zeminli adaptive foreground,
//   * `ic_launcher.png`            — kare legacy ikon,
//   * `ic_launcher_round.png`      — gerçek daire, köşeleri şeffaf legacy ikon.
//
// Yeniden çalıştırmak idempotenttir: şeffaf hâle gelmiş foreground aynı
// eşiği bir kez daha uyguladığında değişmez. npm/ImageMagick/Python gerekmez;
// `image` paketi zaten `pdf` üzerinden kilitlidir.
//
// ignore_for_file: depend_on_referenced_packages, avoid_print

import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

/// Eski varlıktaki kare zemin ~#070A11; simge altını ~#F1D389.
const int _kDarkLimit = 28;
const int _kBrightLimit = 110;
const List<int> _kGold = <int>[241, 211, 137];

/// Adaptive ikonun arka planı (`values/ic_launcher_background.xml`).
const List<int> _kBackground = <int>[0x12, 0x12, 0x18];

/// mdpi legacy ikon 48px; adaptive foreground 108dp (2,25×).
const Map<String, int> _kDensities = <String, int>{
  'mdpi': 48,
  'hdpi': 72,
  'xhdpi': 96,
  'xxhdpi': 144,
  'xxxhdpi': 192,
};

const String _kResRoot = 'android/app/src/main/res';

/// Koyu kareyi şeffaflığa, altın simgeyi opak alfa'ya dönüştürür.
///
/// Aradaki değerler kenar yumuşatma için alfa rampasıdır. Şeffaf piksellerin
/// RGB'si de altın tutulur; aksi hâlde `copyResize` siyah bir halo üretir.
img.Image transparentForeground(img.Image source) {
  final img.Image result = img.Image(
    width: source.width,
    height: source.height,
    numChannels: 4,
  );
  for (int y = 0; y < source.height; y++) {
    for (int x = 0; x < source.width; x++) {
      final img.Pixel p = source.getPixel(x, y);
      final int sourceAlpha = p.a.toInt();
      if (sourceAlpha == 0) {
        result.setPixel(
          x,
          y,
          img.ColorRgba8(_kGold[0], _kGold[1], _kGold[2], 0),
        );
        continue;
      }
      final int lum = (p.r.toInt() + p.g.toInt() + p.b.toInt()) ~/ 3;
      int alpha;
      if (lum <= _kDarkLimit) {
        alpha = 0;
      } else if (lum >= _kBrightLimit) {
        alpha = 255;
      } else {
        alpha = ((lum - _kDarkLimit) * 255) ~/ (_kBrightLimit - _kDarkLimit);
      }
      alpha = (alpha * sourceAlpha) ~/ 255;
      result.setPixel(
        x,
        y,
        img.ColorRgba8(_kGold[0], _kGold[1], _kGold[2], alpha),
      );
    }
  }
  return result;
}

/// Simgeyi koyu zemine alan-blend ile yerleştirir.
img.Image composite(img.Image foreground, int size, {required bool round}) {
  final img.Image result = img.Image(width: size, height: size, numChannels: 4);
  final double radius = size / 2;
  for (int y = 0; y < size; y++) {
    for (int x = 0; x < size; x++) {
      final double dx = x + 0.5 - radius;
      final double dy = y + 0.5 - radius;
      final double distance = dx * dx + dy * dy;
      int mask = 255;
      if (round) {
        // 1px anti-aliasing bandı; daire dışındaki tüm köşeler tam şeffaf.
        const double edge = 1.25;
        final double inner = radius - edge;
        final double outer = radius;
        if (distance >= outer * outer) {
          mask = 0;
        } else if (distance > inner * inner) {
          mask = (((outer - math.sqrt(distance)) / edge) * 255)
              .round()
              .clamp(0, 255)
              .toInt();
        }
      }
      if (mask == 0) {
        result.setPixel(x, y, img.ColorRgba8(0, 0, 0, 0));
        continue;
      }
      final img.Pixel p = foreground.getPixel(x, y);
      final int alpha = (p.a.toInt() * mask) ~/ 255;
      if (alpha == 0) {
        result.setPixel(
          x,
          y,
          img.ColorRgba8(
            _kBackground[0],
            _kBackground[1],
            _kBackground[2],
            mask,
          ),
        );
        continue;
      }
      final double t = alpha / 255;
      result.setPixel(
        x,
        y,
        img.ColorRgba8(
          ((p.r.toInt() * t + _kBackground[0] * (1 - t))).round(),
          ((p.g.toInt() * t + _kBackground[1] * (1 - t))).round(),
          ((p.b.toInt() * t + _kBackground[2] * (1 - t))).round(),
          mask,
        ),
      );
    }
  }
  return result;
}

void writePng(String path, img.Image image) {
  final File file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(img.encodePng(image));
  print('wrote $path (${image.width}x${image.height})');
}

void main() {
  final File source = File(
    '$_kResRoot/mipmap-xxxhdpi/ic_launcher_foreground.png',
  );
  if (!source.existsSync()) {
    stderr.writeln('Kaynak foreground bulunamadı: ${source.path}');
    exit(1);
  }
  final img.Image decoded = img.decodeImage(source.readAsBytesSync())!;
  if (decoded.width != 432 || decoded.height != 432) {
    stderr.writeln('Kaynak foreground 432x432 olmalı.');
    exit(1);
  }
  final img.Image clean = transparentForeground(decoded);

  for (final MapEntry<String, int> entry in _kDensities.entries) {
    final String density = entry.key;
    final int legacySize = entry.value;
    final int foregroundSize = (legacySize * 2.25).round();
    final img.Image foreground = img.copyResize(
      clean,
      width: foregroundSize,
      height: foregroundSize,
      interpolation: img.Interpolation.linear,
    );
    writePng(
      '$_kResRoot/mipmap-$density/ic_launcher_foreground.png',
      foreground,
    );
    // Legacy ikonda simge biraz daha büyük; aksi hâlde 48px'te okunmaz.
    final img.Image art = img.copyResize(
      clean,
      width: (legacySize * 1.35).round(),
      height: (legacySize * 1.35).round(),
      interpolation: img.Interpolation.linear,
    );
    final img.Image padded = img.Image(
      width: legacySize,
      height: legacySize,
      numChannels: 4,
    );
    final int start = ((legacySize - art.width) / 2).round();
    for (int y = 0; y < art.height; y++) {
      for (int x = 0; x < art.width; x++) {
        final int px = start + x;
        final int py = start + y;
        if (px >= 0 && px < legacySize && py >= 0 && py < legacySize) {
          padded.setPixel(px, py, art.getPixel(x, y));
        }
      }
    }
    writePng(
      '$_kResRoot/mipmap-$density/ic_launcher.png',
      composite(padded, legacySize, round: false),
    );
    writePng(
      '$_kResRoot/mipmap-$density/ic_launcher_round.png',
      composite(padded, legacySize, round: true),
    );
  }
}
