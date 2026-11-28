import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/presentation/utils/home_deck_layout.dart';

/// Hayalet yıl boşluğunun karta aktarılması ve karşı yılın gizlenmesi
/// (PARITY_CONTRACT §9.3 / §9.4). Saf matematiktir; `BuildContext` veya widget
/// ağacı kullanılmaz.
void main() {
  group('HomeDeckLayout.ghostYearCardExtension', () {
    test('22 px bantta 15 px yıl: kazanılan pay oranında büyütülür', () {
      final double extension = HomeDeckLayout.ghostYearCardExtension(
        bandHeight: 22,
        fontSize: MemoriaGeometry.ghostYearFontSize,
      );
      final double base = (22 - MemoriaGeometry.ghostYearFontSize) / 2;
      final double gained = base + MemoriaGeometry.ghostYearHeaderShift;

      expect(
        extension,
        closeTo(gained * MemoriaGeometry.ghostYearCardExtensionRatio, 1e-12),
      );
      expect(extension, closeTo(4.875, 1e-12));
      expect(
        extension / MemoriaGeometry.ghostYearCardExtensionRatio,
        closeTo(gained, 1e-12),
      );
    });

    test('rakam bandı doldurduğunda kart uzamaz', () {
      expect(
        HomeDeckLayout.ghostYearCardExtension(bandHeight: 22, fontSize: 22),
        0,
      );
      expect(
        HomeDeckLayout.ghostYearCardExtension(bandHeight: 22, fontSize: 24),
        0,
      );
    });

    test('büyük textScaler ile bant font + 4 olur, pay 3 px olur', () {
      // 15 px × 1.5 = 22.5 px font; GhostYear.bandHeight = max(22, 22.5 + 4).
      final double extension = HomeDeckLayout.ghostYearCardExtension(
        bandHeight: 26.5,
        fontSize: 22.5,
      );

      expect(extension, closeTo(3, 1e-12));
    });

    test('header kayması boşluğun yarısıyla sınırlıdır', () {
      final double extension = HomeDeckLayout.ghostYearCardExtension(
        bandHeight: 22,
        fontSize: 12,
      );

      // slack = 10 → taban 5, kayma en fazla 5 olabilir; kazanç 8 × 0,75.
      expect(extension, closeTo(6, 1e-12));
      expect(extension, lessThanOrEqualTo(22));
      expect(
        HomeDeckLayout.ghostYearHeaderShift(
          bandHeight: 22,
          fontSize: 12,
          requested: 99,
        ),
        closeTo(5, 1e-12),
      );
    });
  });

  group('HomeDeckLayout.hidesGhostYear', () {
    test('yukarı kaydırmada geçmiş yıl gizlenir, gelecek yıl kalır', () {
      const Offset drag = Offset(0, -40);

      expect(HomeDeckLayout.hidesGhostYear(drag, past: true), isTrue);
      expect(HomeDeckLayout.hidesGhostYear(drag, past: false), isFalse);
    });

    test('aşağı kaydırmada gelecek yıl gizlenir, geçmiş yıl kalır', () {
      const Offset drag = Offset(0, 40);

      expect(HomeDeckLayout.hidesGhostYear(drag, past: false), isTrue);
      expect(HomeDeckLayout.hidesGhostYear(drag, past: true), isFalse);
    });

    test('2 px eşik ve altı ile yatay hareket gizleme tetiklemez', () {
      expect(
        HomeDeckLayout.hidesGhostYear(const Offset(0, -1), past: true),
        isFalse,
      );
      expect(
        HomeDeckLayout.hidesGhostYear(const Offset(0, 2), past: false),
        isFalse,
      );
      expect(HomeDeckLayout.hidesGhostYear(Offset.zero, past: true), isFalse);
      expect(
        HomeDeckLayout.hidesGhostYear(const Offset(40, 0), past: false),
        isFalse,
      );
    });
  });

  group('HomeDeckLayout.shouldShowMemoryPane', () {
    test('yalnızca geniş masaüstü pencerelerinde açılır', () {
      expect(HomeDeckLayout.shouldShowMemoryPane(420), isFalse);
      expect(HomeDeckLayout.shouldShowMemoryPane(1024), isFalse);
      expect(
        HomeDeckLayout.shouldShowMemoryPane(HomeDeckLayout.threePaneMinWidth),
        isTrue,
      );
      expect(HomeDeckLayout.shouldShowMemoryPane(1920), isTrue);
    });
  });
}
