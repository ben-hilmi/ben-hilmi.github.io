import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/presentation/widgets/ghost_year.dart';

/// `GhostYear.captionProgress` / `growthProgress` saf yön/mesafe hesabı
/// (PARITY_CONTRACT §9.1).
void main() {
  group('GhostYear.captionProgress', () {
    test('eşik altındaki mesafede caption gizli kalır', () {
      expect(GhostYear.captionProgress(Offset.zero, past: true), 0);
      expect(GhostYear.captionProgress(const Offset(0, 11), past: true), 0);
      expect(GhostYear.captionProgress(const Offset(0, -11), past: false), 0);
    });

    test('doğru yönde 12-36 px arasında 0..1 arasında artar', () {
      expect(
        GhostYear.captionProgress(const Offset(0, 24), past: true),
        closeTo(.5, 1e-12),
      );
      expect(
        GhostYear.captionProgress(const Offset(0, -24), past: false),
        closeTo(.5, 1e-12),
      );
      expect(GhostYear.captionProgress(const Offset(0, 48), past: true), 1);
      expect(GhostYear.captionProgress(const Offset(0, -48), past: false), 1);
    });

    test('ters yön ve yatay kaydırma caption açmaz', () {
      expect(GhostYear.captionProgress(const Offset(0, -48), past: true), 0);
      expect(GhostYear.captionProgress(const Offset(0, 48), past: false), 0);
      expect(GhostYear.captionProgress(const Offset(48, -48), past: true), 0);
    });
  });

  group('GhostYear.growthProgress', () {
    test('caption eşiğinde büyüme henüz başlamaz', () {
      expect(GhostYear.growthProgress(const Offset(0, 12), past: true), 0);
      expect(GhostYear.growthProgress(const Offset(0, 23), past: true), 0);
      expect(GhostYear.growthProgress(const Offset(0, -23), past: false), 0);
    });

    test('doğru yönde 24-72 px arasında 0..1 arasında artar', () {
      expect(
        GhostYear.growthProgress(const Offset(0, 48), past: true),
        closeTo(.5, 1e-12),
      );
      expect(
        GhostYear.growthProgress(const Offset(0, -48), past: false),
        closeTo(.5, 1e-12),
      );
      expect(GhostYear.growthProgress(const Offset(0, 96), past: true), 1);
      expect(GhostYear.growthProgress(const Offset(0, -96), past: false), 1);
    });

    test('ters yön büyüme açmaz', () {
      expect(GhostYear.growthProgress(const Offset(0, -96), past: true), 0);
      expect(GhostYear.growthProgress(const Offset(0, 96), past: false), 0);
    });
  });
}
