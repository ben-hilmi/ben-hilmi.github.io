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

  group('GhostYear.emphasisProgress & fadeProgress', () {
    test('doğru yönde vurgu 0..1 artar, ters yönde 0 kalır', () {
      expect(GhostYear.emphasisProgress(Offset.zero, past: true), 0);
      expect(
        GhostYear.emphasisProgress(const Offset(0, 36), past: true),
        greaterThan(.5),
      );
      expect(GhostYear.emphasisProgress(const Offset(0, 72), past: true), 1);
      expect(GhostYear.emphasisProgress(const Offset(0, -72), past: false), 1);
      expect(GhostYear.emphasisProgress(const Offset(0, -72), past: true), 0);
    });

    test('solma dikey yolculuğun %20..%48 aralığında çalışır', () {
      expect(GhostYear.fadeProgress(const Offset(0, 100), past: true), 0);
      expect(
        GhostYear.fadeProgress(const Offset(0, 250), past: true),
        inInclusiveRange(0.01, 0.99),
      );
      expect(
        GhostYear.fadeProgress(const Offset(0, -360), past: false),
        closeTo(1, 1e-12),
      );
      expect(GhostYear.fadeProgress(const Offset(0, -360), past: true), 0);
    });
  });
}
