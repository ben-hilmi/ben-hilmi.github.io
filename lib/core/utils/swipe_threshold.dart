/// v120 `App.js` kaydırma kurallarının saf Dart karşılığı (PRD v3 §10).
///
/// - 55 px: kart değişimi / "çıt" eşiği
/// - 8 px: swipe ile dikey scroll ayrımı
enum SwipeAxis { horizontal, vertical }

enum SwipeDirection { previous, next }

abstract final class SwipeThreshold {
  static const double notch = 55;
  static const double slop = 8;

  /// [dx]/[dy] toplam sürükleme mesafeleridir (bitiş - başlangıç).
  /// Yatayda sola, dikeyde yukarı kaydırma `next` demektir.
  static SwipeDirection? resolve(
    SwipeAxis axis,
    double dx,
    double dy, {
    double threshold = notch,
  }) {
    final double primary = axis == SwipeAxis.horizontal ? dx : dy;
    final double cross = axis == SwipeAxis.horizontal ? dy : dx;
    if (primary.abs() < threshold) return null;
    if (cross.abs() >= primary.abs()) return null;
    return primary < 0 ? SwipeDirection.next : SwipeDirection.previous;
  }

  /// Dikey listede parmak kaydırdığında yıl değişimini tetiklemeyelim.
  static bool isIntentionalSwipe(
    SwipeAxis axis,
    double dx,
    double dy,
  ) {
    final double primary = axis == SwipeAxis.horizontal ? dx : dy;
    final double cross = axis == SwipeAxis.horizontal ? dy : dx;
    return primary.abs() >= slop && primary.abs() > cross.abs();
  }
}
