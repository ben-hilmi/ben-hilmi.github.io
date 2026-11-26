import 'dart:math' as math;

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

/// [FeatherIcon] için profesyonel tüy kalem geometrisi.
///
/// Tasarım prensipleri:
/// - Sol-alt'tan sağ-üste uzanan 45° eksenli tüy
/// - Belirgin rachis (merkez gövde) — tek dolgulu eğri şerit
/// - Her iki yanda birden fazla barb (tüy dalı) — açılı, gerçekçi
/// - Zarif kavisli kılıf (vane) doldurulmuş, düşük opaklıklı
/// - Keskin bir uç (nib) sol-altta
/// - Tüm çizgiler tema rengiyle uyumlu, çeşitli opaklık katmanlarıyla
class FeatherPainter extends CustomPainter {
  const FeatherPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    Offset p(double dx, double dy) => Offset(dx * s, dy * s);

    canvas.save();
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);

    // ── 1. Kılıf (vane) — kapalı dolgu alanı ──────────────────────────────
    // Tüyün sağ (geniş) tarafı yukarı-sağa, sol tarafı aşağı-sola eğimli.
    final Path vane = Path()
      ..moveTo(s * .50, s * .08)   // tepe
      ..cubicTo(
        s * .78, s * .02,          // sağ kanat üst kontrol
        s * .90, s * .24,          // sağ kanat alt kontrol
        s * .66, s * .56,          // sağ alt uç
      )
      ..cubicTo(
        s * .57, s * .68,          // sağ alt kıvrım
        s * .46, s * .72,          // rachis üstü
        s * .36, s * .68,          // rachis girişi
      )
      ..cubicTo(
        s * .22, s * .60,          // sol iç kontrol
        s * .18, s * .40,          // sol merkez
        s * .50, s * .08,          // tepeye dön
      )
      ..close();

    // Hafif dolgu — derinlik hissi
    final Shader fill = LinearGradient(
      begin: const Alignment(-.5, .6),
      end: const Alignment(.5, -.6),
      colors: <Color>[
        color.withValues(alpha: .03),
        color.withValues(alpha: .13),
        color.withValues(alpha: .06),
      ],
      stops: const <double>[0, .55, 1],
    ).createShader(Rect.fromLTWH(0, 0, s, s));

    canvas.drawPath(
      vane,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = fill,
    );

    // ── 2. Rachis (merkez gövde) — dolgulu şerit ─────────────────────────
    // Tüyün omurgası: ucundan kaidesine uzanan ince eğri bant.
    const double rW = .048; // rachis yarı genişliği (normalize)
    final double angle = math.atan2(s * (.68 - .08), s * (.36 - .50));
    final double dx = math.sin(angle) * rW;
    final double dy = -math.cos(angle) * rW;

    final Path rachis = Path()
      ..moveTo(s * .50, s * .08)
      ..cubicTo(
        s * .455, s * .22,
        s * .40,  s * .46,
        s * .36,  s * .68,
      )
      ..lineTo(s * (.36 + dx), s * (.68 + dy))
      ..cubicTo(
        s * (.40 + dx), s * (.46 + dy),
        s * (.455 + dx), s * (.22 + dy),
        s * (.50 + dx), s * (.08 + dy),
      )
      ..close();

    canvas.drawPath(
      rachis,
      Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: .22),
    );

    // ── 3. Barbs (tüy dalları) — sağ kanat ───────────────────────────────
    // Rachis üzerindeki 5 noktadan sağ kılıf kenarına uzanan çizgiler.
    final Paint barbRight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = .65 * (s / 24)
      ..color = color.withValues(alpha: .28);

    // (rachis üzerindeki nokta) → (vane kenarındaki nokta)
    const List<(double, double, double, double)> rightBarbs = <(double, double, double, double)>[
      (.500, .085, .780, .080), // 1 — en üst
      (.490, .180, .820, .150), // 2
      (.465, .290, .810, .255), // 3
      (.440, .400, .760, .380), // 4
      (.400, .510, .680, .520), // 5 — alt
    ];

    for (final (double x1, double y1, double x2, double y2) in rightBarbs) {
      canvas.drawLine(p(x1, y1), p(x2, y2), barbRight);
    }

    // ── 4. Barbs — sol kanat (daha kısa, biraz daha soluk) ───────────────
    final Paint barbLeft = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = .55 * (s / 24)
      ..color = color.withValues(alpha: .18);

    const List<(double, double, double, double)> leftBarbs = <(double, double, double, double)>[
      (.493, .145, .330, .190), // 1
      (.473, .265, .295, .320), // 2
      (.450, .380, .270, .435), // 3
      (.415, .490, .275, .555), // 4
    ];

    for (final (double x1, double y1, double x2, double y2) in leftBarbs) {
      canvas.drawLine(p(x1, y1), p(x2, y2), barbLeft);
    }

    // ── 5. Vane dış konturu ───────────────────────────────────────────────
    canvas.drawPath(
      vane,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.05 * (s / 24)
        ..color = color.withValues(alpha: .78),
    );

    // ── 6. Rachis üst çizgisi — ince, net çizgi ──────────────────────────
    final Path rachisLine = Path()
      ..moveTo(s * .50, s * .08)
      ..cubicTo(
        s * .455, s * .22,
        s * .40,  s * .46,
        s * .36,  s * .68,
      );

    canvas.drawPath(
      rachisLine,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = .9 * (s / 24)
        ..color = color.withValues(alpha: .55),
    );

    // ── 7. Uç (nib) gövdesi — rachis'in devamı ───────────────────────────
    // Kalemin yazı yazan küçük kısmı; sol-alta kıvrılan ince şerit.
    final Path nibShaft = Path()
      ..moveTo(s * .36,  s * .68)
      ..cubicTo(
        s * .30,  s * .77,
        s * .22,  s * .84,
        s * .14,  s * .93,  // uç noktası
      )
      ..lineTo(s * .18,  s * .895)
      ..cubicTo(
        s * .255, s * .810,
        s * .335, s * .735,
        s * (.36 + dx), s * (.68 + dy),
      )
      ..close();

    canvas.drawPath(
      nibShaft,
      Paint()
        ..style = PaintingStyle.fill
        ..color = color,
    );

    // ── 8. Uç segmenti (kesme noktası) ───────────────────────────────────
    // Nibin en ucundaki küçük üçgen — kalem ucunun keskin görünümü.
    final Path nibTip = Path()
      ..moveTo(s * .14, s * .930)
      ..lineTo(s * .18, s * .895)
      ..lineTo(s * .165, s * .857)
      ..close();

    canvas.drawPath(
      nibTip,
      Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: .70),
    );

    // Uç kontur çizgisi
    canvas.drawPath(
      Path()
        ..moveTo(s * .36, s * .68)
        ..cubicTo(
          s * .30, s * .77,
          s * .22, s * .84,
          s * .14, s * .93,
        ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = .9 * (s / 24)
        ..color = color.withValues(alpha: .65),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant FeatherPainter oldDelegate) =>
      oldDelegate.color != color;
}
