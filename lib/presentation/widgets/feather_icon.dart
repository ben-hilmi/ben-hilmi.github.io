import 'package:flutter/widgets.dart';

/// Uygulama simgesindeki tüy kalemin, tema rengiyle boyanabilen vektör karşılığı.
///
/// Launcher PNG'i opak koyu zemin taşıdığı için doğrudan arayüzde kullanılmaz;
/// bu widget yalnızca tüy siluetini çizer ve rengi [color] parametresinden alır.
class FeatherIcon extends StatelessWidget {
  const FeatherIcon({
    super.key,
    required this.color,
    this.size = 24,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: FeatherPainter(color: color)),
    );
  }
}

/// [FeatherIcon] için ince gövdeli, hafif dolgulu modern tüy kalem geometrisi.
class FeatherPainter extends CustomPainter {
  const FeatherPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double side = size.shortestSide;
    final double unit = side / 24;
    double x(double value) => value * side;
    double y(double value) => value * side;
    Offset p(double dx, double dy) => Offset(x(dx), y(dy));

    canvas.save();
    canvas.translate(
      (size.width - side) / 2,
      (size.height - side) / 2,
    );

    final Path vane = Path()
      ..moveTo(x(.76), y(.09))
      ..cubicTo(x(.48), y(.06), x(.24), y(.17), x(.22), y(.37))
      ..cubicTo(x(.20), y(.52), x(.26), y(.65), x(.36), y(.70))
      ..cubicTo(x(.42), y(.73), x(.49), y(.70), x(.55), y(.63))
      ..cubicTo(x(.67), y(.49), x(.81), y(.27), x(.76), y(.09))
      ..close();

    final Shader fill = LinearGradient(
      begin: Alignment(-.36, .24),
      end: Alignment(.48, -.76),
      colors: <Color>[
        color.withValues(alpha: .04),
        color.withValues(alpha: .16),
      ],
    ).createShader(Rect.fromLTWH(0, 0, side, side));

    canvas.drawPath(
      vane,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = fill,
    );

    final Paint barb = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = .7 * unit
      ..color = color.withValues(alpha: .34);

    for (final (Offset start, Offset end) in <(Offset, Offset)>[
      (p(.27, .64), p(.21, .58)),
      (p(.35, .54), p(.22, .45)),
      (p(.49, .39), p(.28, .30)),
      (p(.61, .25), p(.40, .18)),
      (p(.35, .54), p(.50, .58)),
      (p(.49, .39), p(.65, .42)),
      (p(.61, .25), p(.76, .27)),
    ]) {
      canvas.drawLine(start, end, barb);
    }

    canvas.drawPath(
      vane,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.1 * unit
        ..color = color.withValues(alpha: .74),
    );

    final Path shaft = Path()
      ..moveTo(x(.15), y(.925))
      ..cubicTo(x(.25), y(.70), x(.49), y(.36), x(.76), y(.09))
      ..cubicTo(x(.505), y(.355), x(.275), y(.675), x(.215), y(.895))
      ..close();
    canvas.drawPath(
      shaft,
      Paint()
        ..style = PaintingStyle.fill
        ..color = color,
    );

    final Path nib = Path()
      ..moveTo(x(.15), y(.925))
      ..lineTo(x(.215), y(.895))
      ..lineTo(x(.19), y(.86))
      ..close();
    canvas.drawPath(
      nib,
      Paint()
        ..style = PaintingStyle.fill
        ..color = color,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant FeatherPainter oldDelegate) =>
      oldDelegate.color != color;
}
