import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/services/swipe_nudge.dart';

/// Yıl önizlemesi ve dikey geçiş için hayalet yıl göstergesi.
class GhostYear extends StatelessWidget {
  const GhostYear({
    super.key,
    required this.year,
    required this.yearSuffix,
    required this.color,
    required this.glow,
    required this.onTap,
    this.revealProgress,
    this.revealDateLabel,
    this.revealPast = false,
    this.revealColor,
    this.compact = false,
  });

  static const double _bandHeight = 28;
  static const double _fontSize = 18;

  final int year;
  final String yearSuffix;
  final Color color;
  final Color glow;
  final VoidCallback onTap;
  final ValueListenable<double>? revealProgress;
  final String? revealDateLabel;
  final bool revealPast;
  final Color? revealColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final Widget label = Text(
      '$year$yearSuffix',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: color,
        fontSize: _fontSize,
        height: 1,
        fontWeight: FontWeight.w600,
        letterSpacing: 1,
        shadows: <Shadow>[Shadow(color: glow, blurRadius: 13)],
      ),
    );

    final double height = math.max(
      compact ? 22 : _bandHeight,
      MediaQuery.textScalerOf(context).scale(_fontSize) + (compact ? 4 : 8),
    );
    final ValueListenable<double>? progress = revealProgress;
    final String? date = revealDateLabel;
    final Widget content = progress == null || date == null
        ? label
        : ValueListenableBuilder<double>(
            valueListenable: progress,
            builder: (BuildContext context, double value, Widget? child) {
              final double reveal = revealPast
                  ? SwipeNudgeVisual.pastReveal(value)
                  : SwipeNudgeVisual.futureReveal(value);
              return Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Opacity(opacity: 1 - reveal, child: label),
                  Opacity(opacity: reveal, child: child),
                ],
              );
            },
            child: Text(
              date,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: revealColor ?? color,
                fontSize: 13,
                height: 1,
                fontWeight: FontWeight.w600,
              ),
            ),
          );

    return SizedBox(
      height: height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(widthFactor: 1, child: content),
      ),
    );
  }
}

/// Yıl önizlemesi sırasında kartlarla birlikte hareket eden paralaks katmanı.
class YearParallax extends StatelessWidget {
  const YearParallax({
    super.key,
    required this.yearMotion,
    required this.factor,
    required this.past,
    required this.child,
  });

  final ValueListenable<Offset> yearMotion;
  final double factor;
  final bool past;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Offset>(
      valueListenable: yearMotion,
      builder: (BuildContext context, Offset drag, Widget? parallaxChild) {
        final bool followsDrag = past ? drag.dy > 0 : drag.dy < 0;
        return Transform.translate(
          offset: Offset(0, followsDrag ? drag.dy * factor : 0),
          transformHitTests: false,
          child: parallaxChild,
        );
      },
      child: child,
    );
  }
}
