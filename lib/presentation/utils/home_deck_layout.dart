import 'dart:math' as math;

import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/core/utils/date_labels.dart';

/// Ana ekranın saf düzen ve etiket hesapları.
///
/// Widget ağacına veya `BuildContext`'e bağlı değildir; unit test altında
/// doğrulanabilir. `HomeDeckView` yalnızca bu değerleri kullanır.
abstract final class HomeDeckLayout {
  static const double twoPaneMinWidth = 840;
  static const double wideDeckMaxWidth = 560;

  static double cardWidth(double availableWidth, bool twoPane) => twoPane
      ? math.min(wideDeckMaxWidth, availableWidth * .90)
      : MemoriaGeometry.cardWidth(availableWidth);

  static String yearDateLabel(DateTime date, String language) =>
      '${date.day} ${DateLabels.monthName(date.month, language)}';

  /// Vite `DateGhostIndicators`: ja/zh `年`, ko `년` soneki.
  static String yearSuffix(String language) => switch (language) {
    'ja' || 'zh' => '年',
    'ko' => '년',
    _ => '',
  };
}
