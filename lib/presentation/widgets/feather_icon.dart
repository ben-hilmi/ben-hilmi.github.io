import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Kullanıcının referans gösterdiği tüy kalem vektör görseliyle birebir aynı
/// silüete sahip, her temada yüksek görünürlük sunan özel tüy kalem ikonu.
class FeatherIcon extends StatelessWidget {
  const FeatherIcon({
    super.key,
    required this.color,
    this.size = 88,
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

/// Referans tüy kalem vektör silüetini hassas bezier eğrileriyle çizen
/// CustomPainter. Kompozisyon: altta kavisli mürekkep savurma çizgisi
/// (swash), ortada uçlu mürekkep ucu (nib) + bilezikler, üstte iki kanatlı
/// saçaklı tüy gövdesi.
class FeatherPainter extends CustomPainter {
  const FeatherPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    Offset p(double dx, double dy) => Offset(dx * s, dy * s);

    // Temiz kesik delik ve yarık için katman kaydediyoruz
    canvas.saveLayer(Rect.fromLTWH(0, 0, size.width, size.height), Paint());
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);

    final Paint fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = color;

    // ── Geometri: tüy ekseni (omurga) ─────────────────────────────────────
    final Offset axisBase = p(0.32, 0.645); // tüyün kökü (bilezik üstü)
    final Offset axisTip = p(0.885, 0.065); // tüyün sivri ucu
    final Offset axis = axisTip - axisBase;
    final Offset dir = axis / axis.distance; // birim: kökten uca doğru
    final Offset nrm = Offset(dir.dy, -dir.dx); // birim dik: sol-üst yön

    Offset spineAt(double t) => axisBase + axis * t;

    // Tüy genişlik profili: tabanda dar, ortada geniş, ucta sivri
    double vaneWidth(double t, double maxWidth) =>
        maxWidth * s * math.sin(math.pow(t, 0.8).toDouble() * math.pi);

    // ── 1. Alt / sağ kanat (daha dar) ────────────────────────────────────
    Path buildVane({
      required double sign,
      required double maxWidth,
      required int barbCount,
      required double tStart,
      required double tEnd,
    }) {
      final Path path = Path();
      path.moveTo(
        (spineAt(tStart) + nrm * (sign * 0.02 * s)).dx,
        (spineAt(tStart) + nrm * (sign * 0.02 * s)).dy,
      );

      final double step = (tEnd - tStart) / (barbCount - 1);
      for (int i = 0; i < barbCount; i++) {
        final double t = tStart + step * i;
        final double w = vaneWidth(t, maxWidth);
        final Offset root = spineAt(t);

        // Saçak ucu: dikenli, tüy ucuna doğru süpürülmüş
        final Offset barbTip =
            root + nrm * (sign * w) + dir * (w * 0.55);
        path.lineTo(barbTip.dx, barbTip.dy);

        // İki saçak arasındaki iç çentik (omurgaya yakın)
        if (i < barbCount - 1) {
          final double tNext = t + step * 0.5;
          final Offset notch =
              spineAt(tNext) + nrm * (sign * vaneWidth(tNext, maxWidth) * 0.72);
          path.lineTo(notch.dx, notch.dy);
        }
      }

      // Sivri tüy ucu
      path.lineTo(axisTip.dx, axisTip.dy);
      path.close();
      return path;
    }

    // Alt kanat: tabanda başlamaz, altındaki saçaklar ayrık çizilir
    canvas.drawPath(
      buildVane(
        sign: 1,
        maxWidth: 0.135,
        barbCount: 7,
        tStart: 0.16,
        tEnd: 0.88,
      ),
      fillPaint,
    );

    // Üst kanat: kökten başlar
    canvas.drawPath(
      buildVane(
        sign: -1,
        maxWidth: 0.16,
        barbCount: 8,
        tStart: 0.04,
        tEnd: 0.88,
      ),
      fillPaint,
    );

    // ── 2. Kökteki ayrık tüy saçakları (Base Wisps) ─────────────────────
    final Paint wispPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.022 * s
      ..color = color;

    canvas.drawLine(p(0.255, 0.615), p(0.155, 0.575), wispPaint);
    canvas.drawLine(p(0.275, 0.565), p(0.185, 0.505), wispPaint);
    canvas.drawLine(p(0.315, 0.520), p(0.245, 0.445), wispPaint);

    // ── 3. Çift bilezik (Double Collar Bands) ────────────────────────────
    Path collarBand(Offset center, double halfLength, double halfThick) {
      return Path()
        ..moveTo(
          (center + nrm * halfLength - dir * halfThick).dx,
          (center + nrm * halfLength - dir * halfThick).dy,
        )
        ..lineTo(
          (center + nrm * halfLength + dir * halfThick).dx,
          (center + nrm * halfLength + dir * halfThick).dy,
        )
        ..lineTo(
          (center - nrm * halfLength + dir * halfThick).dx,
          (center - nrm * halfLength + dir * halfThick).dy,
        )
        ..lineTo(
          (center - nrm * halfLength - dir * halfThick).dx,
          (center - nrm * halfLength - dir * halfThick).dy,
        )
        ..close();
    }

    canvas.drawPath(collarBand(axisBase - dir * (0.028 * s), 0.05 * s, 0.014 * s), fillPaint);
    canvas.drawPath(collarBand(axisBase - dir * (0.062 * s), 0.052 * s, 0.014 * s), fillPaint);

    // ── 4. Mürekkep ucu (Nib) ────────────────────────────────────────────
    final Offset nibTip = axisBase - dir * (0.30 * s);
    final Path nib = Path()
      ..moveTo(
        (axisBase + nrm * (0.052 * s)).dx,
        (axisBase + nrm * (0.052 * s)).dy,
      )
      ..cubicTo(
        (axisBase + nrm * (0.06 * s) - dir * (0.12 * s)).dx,
        (axisBase + nrm * (0.06 * s) - dir * (0.12 * s)).dy,
        (axisBase + nrm * (0.02 * s) - dir * (0.23 * s)).dx,
        (axisBase + nrm * (0.02 * s) - dir * (0.23 * s)).dy,
        nibTip.dx,
        nibTip.dy,
      )
      ..cubicTo(
        (axisBase - nrm * (0.03 * s) - dir * (0.22 * s)).dx,
        (axisBase - nrm * (0.03 * s) - dir * (0.22 * s)).dy,
        (axisBase - nrm * (0.075 * s) - dir * (0.10 * s)).dx,
        (axisBase - nrm * (0.075 * s) - dir * (0.10 * s)).dy,
        (axisBase - nrm * (0.052 * s)).dx,
        (axisBase - nrm * (0.052 * s)).dy,
      )
      ..close();

    canvas.drawPath(nib, fillPaint);

    // ── 5. Mürekkep deliği ve uç yarığı (Shaped Cutouts) ─────────────────
    final Paint clearPaint = Paint()..blendMode = BlendMode.clear;

    final Offset breathHole = axisBase - dir * (0.135 * s);
    canvas.drawCircle(breathHole, 0.024 * s, clearPaint);

    canvas.drawLine(
      breathHole,
      nibTip,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 0.042 * (s / 24)
        ..blendMode = BlendMode.clear,
    );

    // ── 6. Altta kavisli mürekkep savurma çizgisi (Swash) ────────────────
    // Dış (alt) kenar → uç → iç (üst) kenar → başa dönüş
    final Path swash = Path()
      ..moveTo(0.115 * s, 0.905 * s)
      ..cubicTo(
        0.32 * s, 1.005 * s,
        0.62 * s, 1.010 * s,
        0.835 * s, 0.835 * s,
      )
      ..cubicTo(
        0.955 * s, 0.735 * s,
        0.965 * s, 0.615 * s,
        0.850 * s, 0.598 * s,
      )
      ..cubicTo(
        0.895 * s, 0.665 * s,
        0.865 * s, 0.760 * s,
        0.775 * s, 0.815 * s,
      )
      ..cubicTo(
        0.605 * s, 0.945 * s,
        0.335 * s, 0.965 * s,
        0.145 * s, 0.868 * s,
      )
      ..close();

    canvas.drawPath(swash, fillPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant FeatherPainter oldDelegate) =>
      oldDelegate.color != color;
}
