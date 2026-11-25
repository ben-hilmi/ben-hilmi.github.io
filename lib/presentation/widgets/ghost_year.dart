import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/utils/motion.dart';
import '../../domain/services/swipe_nudge.dart';

/// Yıl önizlemesi ve dikey geçiş için hayalet yıl göstergesi.
///
/// Premium katman (25.11.2026, `docs/PARITY_CONTRACT.md` §9.1): yıl değişince
/// etiket odometre gibi yuvarlanır (`reduceMotion` altında anında değişir),
/// rakamlar tabular figures ile sabit genişlikte kalır ve `rollLag` ile
/// üst/alt bant arasında hafif bir stagger oluşur.
class GhostYear extends StatefulWidget {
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
    this.rollLag = 0,
  });

  static const double _bandHeight = 22;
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

  /// Stagger (0..1): bu bant yuvarlanmaya animasyonun kaçta başlasın.
  final double rollLag;

  static double bandHeight(BuildContext context) => math.max(
    _bandHeight,
    MediaQuery.textScalerOf(context).scale(_fontSize) + 4,
  );

  @override
  State<GhostYear> createState() => _GhostYearState();
}

class _GhostYearState extends State<GhostYear>
    with SingleTickerProviderStateMixin {
  late final AnimationController _roll;
  int? _outgoingYear;
  bool _outgoingForward = true;

  @override
  void initState() {
    super.initState();
    _roll = AnimationController(
      vsync: this,
      duration: MemoriaGeometry.ghostRoll,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _roll.duration = motionDuration(context, MemoriaGeometry.ghostRoll);
  }

  @override
  void didUpdateWidget(GhostYear old) {
    super.didUpdateWidget(old);
    if (old.year == widget.year) return;
    _outgoingForward = widget.year > old.year;
    _outgoingYear = old.year;
    if (reduceMotion(context)) {
      _outgoingYear = null;
      return;
    }
    _roll.forward(from: 0).whenComplete(() {
      if (mounted && _outgoingYear != null) {
        setState(() => _outgoingYear = null);
      }
    });
  }

  @override
  void dispose() {
    _roll.dispose();
    super.dispose();
  }

  Widget _label(int year) => Text(
    '$year${widget.yearSuffix}',
    textAlign: TextAlign.center,
    style: TextStyle(
      color: widget.color,
      fontSize: GhostYear._fontSize,
      height: 1,
      fontWeight: FontWeight.w600,
      letterSpacing: 1,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      shadows: <Shadow>[Shadow(color: widget.glow, blurRadius: 13)],
    ),
  );

  /// Gün göstergesiyle aynı odometre dili: eski yıl yukarı kayarak söner,
  /// yeni yıl alttan (geri sarmada üstten) gelir.
  Widget _withRoll(Widget incoming) {
    final int? outgoingYear = _outgoingYear;
    if (outgoingYear == null) return incoming;
    final double lag = widget.rollLag.clamp(0.0, .6);
    final double v = _roll.value;
    final double inT = smoothOutCurve.transform(
      ((v - lag) / (1 - lag)).clamp(0.0, 1.0),
    );
    final double outT = Curves.easeInCubic.transform((v / .55).clamp(0.0, 1.0));
    final double dir = _outgoingForward ? 1 : -1;
    final double slide = MemoriaGeometry.ghostRollSlide;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: <Widget>[
        Opacity(
          opacity: 1 - outT,
          child: Transform.translate(
            offset: Offset(0, -dir * slide * outT),
            child: _label(outgoingYear),
          ),
        ),
        Opacity(
          opacity: inT,
          child: Transform.translate(
            offset: Offset(0, dir * slide * (1 - inT)),
            child: incoming,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget label = _withRoll(_label(widget.year));

    final ValueListenable<double>? progress = widget.revealProgress;
    final String? date = widget.revealDateLabel;
    final Widget content = progress == null || date == null
        ? label
        : ValueListenableBuilder<double>(
            valueListenable: progress,
            builder: (BuildContext context, double value, Widget? child) {
              final double reveal = widget.revealPast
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
                color: widget.revealColor ?? widget.color,
                fontSize: 13,
                height: 1,
                fontWeight: FontWeight.w600,
              ),
            ),
          );

    return SizedBox(
      key: const Key('ghost_year_band'),
      height: GhostYear.bandHeight(context),
      // Görsel bant 22px kalsa da dokunma hedefi 44dp olmalı. OverflowBox
      // yerleşimi (ve `bandHeight`'ten türetilen kart kırpma payını)
      // değiştirmeden hit alanını büyütür.
      child: _GhostYearHitTarget(
        minimumHeight: MemoriaGeometry.minimumTouchTarget,
        child: GestureDetector(
          key: const Key('ghost_year_hit_area'),
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Center(widthFactor: 1, child: content),
        ),
      ),
    );
  }
}

/// Görsel bant 22px'te kalırken dokunma hedefini 44dp'ye çıkarır.
///
/// [RenderBox.hitTest] kendi sınırlarının dışındaki noktaları çocuğa
/// iletmediğinden `OverflowBox` yeterli değildir; bu render nesnesi ebeveyn
/// boyutunu korur ve hit test'i (kaydırılmış) 44px'lik çocuğa devreder.
class _GhostYearHitTarget extends SingleChildRenderObjectWidget {
  const _GhostYearHitTarget({
    required this.minimumHeight,
    required super.child,
  });

  final double minimumHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGhostYearHitTarget(minimumHeight: minimumHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGhostYearHitTarget renderObject,
  ) {
    renderObject.minimumHeight = minimumHeight;
  }
}

class _RenderGhostYearHitTarget extends RenderProxyBox {
  _RenderGhostYearHitTarget({required this._minimumHeight});

  double _minimumHeight;
  double _offsetY = 0;

  set minimumHeight(double value) {
    if (value == _minimumHeight) return;
    _minimumHeight = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final RenderBox? child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    final double bandHeight = constraints.constrainHeight(0);
    final double hitHeight = bandHeight > _minimumHeight
        ? bandHeight
        : _minimumHeight;
    final double width = constraints.constrainWidth(double.infinity);
    child.layout(BoxConstraints.tightFor(width: width, height: hitHeight));
    _offsetY = (bandHeight - hitHeight) / 2;
    size = Size(width, bandHeight);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // 22px'lik görsel bandın dışında kalan 11px'lik üst/alt pay da tıklanabilir.
    return hitTestChildren(result, position: position);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final RenderBox? child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: Offset(0, _offsetY),
      position: position,
      hitTest: (BoxHitTestResult result, Offset transformed) =>
          child.hitTest(result, position: transformed),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final RenderBox? child = this.child;
    if (child == null) return;
    context.paintChild(child, offset + Offset(0, _offsetY));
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
