import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

enum DeckCardRole { previousDay, nextDay, previousYear, nextYear, current }

/// Card positions and easing inputs from the v120 deck.
final class DeckCardMotion {
  const DeckCardMotion({
    required this.offset,
    required this.scale,
    required this.opacity,
    required this.blur,
    required this.rotateX,
    required this.rotateY,
  });

  static const double horizontalTravel = 420;
  static const double verticalTravel = 740;
  static const double restHorizontal = 342;
  static const double restVertical = 640;
  static const double restScale = .92;
  static const double restOpacity = .28;
  static const double restBlur = 4;
  static const double yearGhostParallax = .06;

  /// Kart kaydırması bittikten sonra üst kontrollerin geri dönme gecikmesi.
  ///
  /// Bu bir UI geçişi değil, PARITY_CONTRACT §9.1 ile sabitlenen etkileşim
  /// debounce'udur: hayalet odometresinin 180 ms'lik pencerede tamamlanmasını
  /// bekler. `MemoriaMotion` ailesine dahil edilmez; 220 ms'ye çekilmesi
  /// kontrolleri geç görünür kılar ve test sözleşmesini bozar.
  static const Duration controlRestoreDelay = Duration(milliseconds: 180);

  final Offset offset;
  final double scale;
  final double opacity;
  final double blur;
  final double rotateX;
  final double rotateY;

  factory DeckCardMotion.forCard({
    required DeckCardRole role,
    required Offset drag,
    required Size cardSize,
  }) {
    if (role == DeckCardRole.current) {
      return DeckCardMotion(
        offset: drag,
        scale: 1,
        opacity: 1,
        blur: 0,
        rotateX: drag.dy / verticalTravel * 12,
        rotateY: -drag.dx / horizontalTravel * 12,
      );
    }
    final bool vertical =
        role == DeckCardRole.previousYear || role == DeckCardRole.nextYear;
    final bool previous =
        role == DeckCardRole.previousDay || role == DeckCardRole.previousYear;
    final double side = previous ? -1 : 1;
    final double along = vertical ? drag.dy : drag.dx;
    final double across = vertical ? drag.dx : drag.dy;
    // Keep the v120 positions on large displays. On shorter screens the
    // preview rests just outside the card so the next year can peek in early.
    final double rest = vertical
        ? math.min(restVertical, cardSize.height + 14)
        : restHorizontal;
    final double travel = vertical ? verticalTravel : horizontalTravel;
    final double progress = (along.abs() / travel).clamp(0, 1);
    final bool incoming = along * side < 0;
    final double distance = incoming
        ? rest * (1 - progress)
        : rest + 60 * progress;
    final double otherProgress =
        (across.abs() / (vertical ? horizontalTravel : verticalTravel)).clamp(
          0,
          1,
        );
    // Year cards reveal faster than side cards, just as in v120.
    final double reveal = vertical
        ? 1 - (1 - progress) * (1 - progress)
        : progress;
    final double rotation = incoming ? 12 * (1 - progress) : 12 + 6 * progress;
    return DeckCardMotion(
      offset: vertical
          ? Offset(0, side * distance)
          : Offset(side * distance, 0),
      scale: incoming
          ? restScale + progress * (1 - restScale)
          : restScale - .04 * progress,
      opacity: incoming
          ? restOpacity + reveal * (1 - restOpacity)
          : restOpacity * (1 - math.max(progress, otherProgress)),
      blur: incoming
          ? restBlur * (1 - reveal)
          : restBlur + 2 * math.max(progress, otherProgress),
      rotateX: vertical ? -side * rotation : 0,
      rotateY: vertical ? 0 : side * rotation,
    );
  }
}
