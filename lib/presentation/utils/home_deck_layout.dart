import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/core/utils/date_labels.dart';

/// Ana ekranın saf düzen ve etiket hesapları.
///
/// Widget ağacına veya `BuildContext`'e bağlı değildir; unit test altında
/// doğrulanabilir. `HomeDeckView` yalnızca bu değerleri kullanır.
abstract final class HomeDeckLayout {
  static const double twoPaneMinWidth = 840;
  static const double wideDeckMaxWidth = 560;

  /// Üç panelli masaüstü düzeni (takvim + kart + anı paneli) yalnızca gerçekten
  /// geniş pencerelerde açılır; telefon ve küçük tablet aynı kalır.
  static const double desktopChromeMinWidth = 1200;
  static const double threePaneMinWidth = 1440;
  static const double memoryPaneWidth = 340;
  static const double threePaneMaxWidth = 1600;

  static bool shouldShowMemoryPane(double width) => width >= threePaneMinWidth;

  static double cardWidth(double availableWidth, bool twoPane) => twoPane
      ? math.min(wideDeckMaxWidth, availableWidth * .90)
      : MemoriaGeometry.cardWidth(availableWidth);

  /// Rakamın header yönüne kaydırılacak etkin mesafe (px, §9.3).
  ///
  /// [`requested`] varsayılan olarak `ghostYearHeaderShift`'tir; rakamı bandın
  /// dışına taşırmamak için boşluğun yarısıyla sınırlanır.
  static double ghostYearHeaderShift({
    required double bandHeight,
    required double fontSize,
    double? requested,
  }) {
    final double slack = bandHeight - fontSize;
    if (slack <= 0) return 0;
    return math.min(
      requested ?? MemoriaGeometry.ghostYearHeaderShift,
      slack / 2,
    );
  }

  /// Hayalet yıl bandındaki ölçeklenmiş rakamın yanında kalan boşluğun
  /// karta aktarılan kısmı (px, PARITY_CONTRACT §9.3).
  ///
  /// Rakam önce header yönüne etkin kayma kadar taşınır; bant içinde kart
  /// tarafında açılan pay `ghostYearCardExtensionRatio` ile çarpılır. Üst
  /// bandın alt kenarı kartın üstünü, alt bandın üst kenarı kartın altını
  /// büyütür. Sonuç bant yüksekliğiyle sınırlıdır.
  static double ghostYearCardExtension({
    required double bandHeight,
    required double fontSize,
  }) {
    final double slack = bandHeight - fontSize;
    if (slack <= 0) return 0;
    final double gained =
        slack / 2 +
        ghostYearHeaderShift(bandHeight: bandHeight, fontSize: fontSize);
    return math.min(
      gained * MemoriaGeometry.ghostYearCardExtensionRatio,
      bandHeight,
    );
  }

  /// Dikey sürüklemede mikro hareketleri yok saymak için eşik (px, §9.4).
  static const double ghostYearHideThreshold = 2;

  /// Kart yukarı kayarken geçmiş yıl, aşağı kayarken gelecek yıl gizlenir.
  ///
  /// Yatay kaydırma burada ele alınmaz; `_swipeIndicator` zaten iki yılı da
  /// gizler. Saf fonksiyondur; Widget ağacına bağlı değildir.
  static bool hidesGhostYear(Offset drag, {required bool past}) {
    if (drag.dy.abs() <= ghostYearHideThreshold) return false;
    return past ? drag.dy < 0 : drag.dy > 0;
  }

  static String yearDateLabel(DateTime date, String language) =>
      '${date.day} ${DateLabels.monthName(date.month, language)}';

  /// Vite `DateGhostIndicators`: ja/zh `年`, ko `년` soneki.
  static String yearSuffix(String language) => switch (language) {
    'ja' || 'zh' => '年',
    'ko' => '년',
    _ => '',
  };
}
