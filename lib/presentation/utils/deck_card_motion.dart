/// Eski React destesindeki `cardStyle(role)` davranışının Flutter karşılığı.
///
/// `PageView` sayfaları zaten aynı `delta` kadar öteler; bu sınıf yalnızca
/// komşu kartlara derinlik (ölçek/opaklık), 14px görsel boşluk ve dikey yıl
/// hareketini tüm kartlara taşıyan dönüşümü üretir. Saf Dart olduğu için
/// widget ağacı olmadan birim test edilebilir.
final class DeckCardMotion {
  const DeckCardMotion._({
    required this.scale,
    required this.opacity,
    required this.dx,
    required this.dy,
  });

  /// Vite `calc(±100% ± 14px + delta)` ifadesindeki sabit kart boşluğu.
  static const double neighborGap = 14;

  /// Odaktan uzaklaştıkça kartın küçülme oranı (`restScale`'dan daha yumuşak).
  static const double neighborScale = .93;

  /// Vite `incoming` kartların 0.85 taban opaklığına yakın, okunabilir değer.
  static const double neighborOpacity = .78;

  /// Gelen kart parmakla birlikte opaklığını artırır; giden kart hafif solar.
  static const double incomingOpacityBoost = .18;
  static const double outgoingOpacityDrop = .12;

  /// Hayalet yıl etiketleri kart destesinden daha yavaş hareket eder.
  static const double yearGhostParallax = .35;

  static const double _minOpacity = .45;

  factory DeckCardMotion.forCard({
    required int index,
    required double page,
    required double yearDy,
  }) {
    final double signed = index - page;
    final double distance = signed.abs().clamp(0, 1).toDouble();
    // Yalnızca komşu kartlar derinlik kazanır; odak kartı 400ms boyunca
    // tam ölçek ve tam opaklıkta parmağını izler (React `role === center`).
    final double neighborWeight = ((distance - .5) / .5).clamp(0, 1).toDouble();
    final double pageDelta = (page - page.round()).clamp(-.5, .5).toDouble();
    final double dragProgress = (pageDelta.abs() / .5).clamp(0, 1).toDouble();
    final bool incoming =
        (signed > 0 && pageDelta > 0) || (signed < 0 && pageDelta < 0);

    final double scale = _lerp(1, neighborScale, neighborWeight);
    final double baseOpacity = _lerp(1, neighborOpacity, neighborWeight);
    final double opacityDelta = incoming
        ? incomingOpacityBoost
        : -outgoingOpacityDrop;
    final double opacity =
        (baseOpacity + opacityDelta * dragProgress * neighborWeight)
            .clamp(_minOpacity, 1)
            .toDouble();
    final double dx = signed == 0
        ? 0
        : signed.sign * neighborGap * neighborWeight;

    return DeckCardMotion._(scale: scale, opacity: opacity, dx: dx, dy: yearDy);
  }

  final double scale;
  final double opacity;
  final double dx;
  final double dy;

  static double _lerp(double a, double b, double t) => a + (b - a) * t;
}
