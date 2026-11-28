import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/utils/motion.dart';
import '../utils/deck_card_motion.dart';
import '../utils/home_deck_layout.dart';
import '../../domain/services/swipe_nudge.dart';

/// Yıl önizlemesi ve dikey geçiş için hayalet yıl göstergesi.
///
/// Premium katman (25.11.2026, `docs/PARITY_CONTRACT.md` §9.1): yıl değişince
/// etiket odometre gibi yuvarlanır (`reduceMotion` altında anında değişir),
/// rakamlar tabular figures ile sabit genişlikte kalır ve `rollLag` ile
/// üst/alt bant arasında hafif bir stagger oluşur. Gerçek sürüklemede küçük
/// bir tarih caption'ı önce görünür, ardından yıl + caption birlikte hafifçe
/// büyür (§9.1) ve gün göstergeleriyle aynı derinlik/vurgu/solma geçişini
/// uygular (pasif 0.92 ölçek → vurgu rengi + glow → hedef kart yaklaşırken
/// yumuşak sönme). Alt bantta caption yılın üstünde, üst bantta altındadır.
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
    this.highlightColor,
    this.dragMotion,
    this.rollLag = 0,
  });

  static const double _bandHeight = 22;

  final int year;
  final String yearSuffix;
  final Color color;
  final Color glow;
  final VoidCallback onTap;
  final ValueListenable<double>? revealProgress;
  final String? revealDateLabel;
  final bool revealPast;
  final Color? revealColor;
  final Color? highlightColor;

  /// Gerçek sürükleme; yön/miktar caption'ı ve geçiş efektini açar.
  final ValueListenable<Offset>? dragMotion;

  /// Stagger (0..1): bu bant yuvarlanmaya animasyonun kaçta başlasın.
  final double rollLag;

  /// `TextScaler` uygulanmış pasif yıl fontu. Bant yüksekliği ve karta
  /// aktarılan boşluk (§9.3) aynı ölçekten türetilir.
  static double scaledFontSize(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(MemoriaGeometry.ghostYearFontSize);

  static double bandHeight(BuildContext context) =>
      math.max(_bandHeight, scaledFontSize(context) + 4);

  /// Dikey sürüklemenin yön/mesafesini caption opaklık girdisine (0..1)
  /// çevirir. Üst bant [`past`] için `dy > 0`, alt bant için `dy < 0` doğrudur.
  static double captionProgress(Offset drag, {required bool past}) {
    final double directed = past ? drag.dy : -drag.dy;
    return ((directed - MemoriaGeometry.ghostYearCaptionStart) /
            (MemoriaGeometry.ghostYearCaptionFull -
                MemoriaGeometry.ghostYearCaptionStart))
        .clamp(0.0, 1.0);
  }

  /// Aynı yön/mesafeyi büyüme girdisine (0..1) çevirir.
  ///
  /// `ghostYearGrowthStart` caption eşiğinden büyük olduğu için caption önce
  /// görünür, büyüme sonra başlar.
  static double growthProgress(Offset drag, {required bool past}) {
    final double directed = past ? drag.dy : -drag.dy;
    return ((directed - MemoriaGeometry.ghostYearGrowthStart) /
            (MemoriaGeometry.ghostYearGrowthFull -
                MemoriaGeometry.ghostYearGrowthStart))
        .clamp(0.0, 1.0);
  }

  /// Yan gün göstergelerindeki sürükleme vurgusu (0..1): sürükleme başlar
  /// başlamaz ölçek derinliğini (0.92 → 1.0), highlight tonunu ve glow'u açar.
  static double emphasisProgress(Offset drag, {required bool past}) {
    final double directed = past ? drag.dy : -drag.dy;
    if (directed <= 0) return 0;
    return Curves.easeOut.transform(
      (directed / MemoriaGeometry.ghostYearGrowthFull).clamp(0.0, 1.0),
    );
  }

  /// Gelen yıl kartı merkeze yaklaşırken (dikey yolculuğun %20..%48 aralığı)
  /// hayalet yılı yumuşakça söndürür (yan gün göstergeleriyle aynı pencere).
  static double fadeProgress(Offset drag, {required bool past}) {
    final double directed = past ? drag.dy : -drag.dy;
    if (directed <= 0) return 0;
    final double progress = (directed / DeckCardMotion.verticalTravel).clamp(
      0.0,
      1.0,
    );
    return Curves.easeInOut.transform(((progress - .20) / .28).clamp(0.0, 1.0));
  }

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

  Widget _label(int year, {double emphasis = 0}) {
    final Color highlight =
        widget.highlightColor ?? widget.revealColor ?? widget.color;
    final Color color = emphasis <= 0
        ? widget.color
        : Color.lerp(
                widget.color,
                highlight,
                emphasis * MemoriaGeometry.ghostDragTint,
              ) ??
              widget.color;
    final Color glowColor = emphasis <= 0
        ? widget.glow
        : Color.lerp(widget.glow, highlight.withValues(alpha: .45), emphasis) ??
              widget.glow;
    return Text(
      '$year${widget.yearSuffix}',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: color,
        fontSize: MemoriaGeometry.ghostYearFontSize,
        height: 1,
        fontWeight: FontWeight.w600,
        letterSpacing: 1,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        shadows: <Shadow>[
          Shadow(
            color: glowColor,
            blurRadius: 13 + MemoriaGeometry.ghostDragGlow * emphasis,
          ),
        ],
      ),
    );
  }

  /// Gün göstergesiyle aynı odometre dili: eski yıl yukarı kayarak söner,
  /// yeni yıl alttan (geri sarmada üstten) gelir.
  Widget _withRoll(Widget incoming, {double emphasis = 0}) {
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
            child: _label(outgoingYear, emphasis: emphasis),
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

  Widget _buildAnimatedContent(
    BuildContext context, {
    required Offset offset,
    required double nudgeValue,
    required double shift,
  }) {
    final bool reduced = reduceMotion(context);
    final bool past = widget.revealPast;
    final bool nudgeActive = nudgeValue > .01;
    final double emphasis = reduced || nudgeActive
        ? 0
        : GhostYear.emphasisProgress(offset, past: past);
    final double fade = reduced || nudgeActive
        ? 0
        : GhostYear.fadeProgress(offset, past: past);
    final double caption = nudgeActive
        ? 0
        : GhostYear.captionProgress(offset, past: past);
    final double growth = reduced || nudgeActive
        ? 0
        : GhostYear.growthProgress(offset, past: past);

    final Widget label = AnimatedBuilder(
      animation: _roll,
      builder: (BuildContext context, _) => _withRoll(
        _label(widget.year, emphasis: emphasis),
        emphasis: emphasis,
      ),
    );

    final ValueListenable<double>? progress = widget.revealProgress;
    final String? date = widget.revealDateLabel;
    final Widget content = progress == null || date == null
        ? label
        : Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Opacity(
                opacity:
                    1 -
                    (past
                        ? SwipeNudgeVisual.pastReveal(nudgeValue)
                        : SwipeNudgeVisual.futureReveal(nudgeValue)),
                child: label,
              ),
              Opacity(
                opacity: past
                    ? SwipeNudgeVisual.pastReveal(nudgeValue)
                    : SwipeNudgeVisual.futureReveal(nudgeValue),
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
              ),
            ],
          );

    Widget body;
    if (caption <= 0 || date == null) {
      body = content;
    } else {
      final double size =
          MemoriaGeometry.ghostYearCaptionSize *
          MediaQuery.textScalerOf(context).scale(1);
      final Widget captionText = Opacity(
        opacity: reduced ? 1 : Curves.easeOut.transform(caption),
        child: Text(
          date,
          key: Key(
            past ? 'ghost_year_past_caption' : 'ghost_year_future_caption',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: widget.revealColor ?? widget.color,
            fontSize: size,
            height: 1,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      body = Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: <Widget>[
          // Caption üstteyse yıl aşağı, alttaysa yukarı kaydırılır;
          // böylece iki satır çakışmadan birlikte ölçeklenir.
          Transform.translate(
            // 11px caption ile iki satırın çakışmaması için ek boşluk.
            offset: Offset(0, past ? -(size + 12) : (size + 12)),
            child: content,
          ),
          if (past)
            Positioned(left: 0, right: 0, bottom: 0, child: captionText)
          else
            Positioned(left: 0, right: 0, top: 0, child: captionText),
        ],
      );
    }

    if (growth > 0) {
      body = Transform.scale(
        scale: 1 + MemoriaGeometry.ghostYearDragScale * growth,
        transformHitTests: false,
        child: body,
      );
    }

    // Rakamı üst bantta yukarı, alt bantta aşağı kaydırırız (§9.3). Büyük
    // `textScaler` ile kayma boşluğa göre sınırlanır; kazanılan iç boşluk
    // `ghostYearCardExtension` ile kart kenarına aktarılır. Görsel kaydırma
    // hit test'ini etkilemez, 44 dp hedef bantta merkezde kalır.
    Widget shifted = Transform.translate(
      offset: Offset(0, past ? -shift : shift),
      transformHitTests: false,
      child: body,
    );

    if (fade > 0) {
      shifted = Opacity(opacity: 1 - fade, child: shifted);
    }

    final double depthScale = reduced ? 1.0 : (.92 + .08 * emphasis);
    return Transform.scale(
      scale: depthScale,
      transformHitTests: false,
      child: shifted,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double shift = HomeDeckLayout.ghostYearHeaderShift(
      bandHeight: GhostYear.bandHeight(context),
      fontSize: GhostYear.scaledFontSize(context),
    );
    final ValueListenable<Offset>? drag = widget.dragMotion;
    final ValueListenable<double>? nudge = widget.revealProgress;

    Widget buildWith({required Offset offset, required double nudgeValue}) =>
        _buildAnimatedContent(
          context,
          offset: offset,
          nudgeValue: nudgeValue,
          shift: shift,
        );

    final Widget visual;
    if (drag == null && nudge == null) {
      visual = buildWith(offset: Offset.zero, nudgeValue: 0);
    } else if (drag == null) {
      visual = ValueListenableBuilder<double>(
        valueListenable: nudge!,
        builder: (BuildContext context, double nudgeValue, _) =>
            buildWith(offset: Offset.zero, nudgeValue: nudgeValue),
      );
    } else if (nudge == null) {
      visual = ValueListenableBuilder<Offset>(
        valueListenable: drag,
        builder: (BuildContext context, Offset offset, _) =>
            buildWith(offset: offset, nudgeValue: 0),
      );
    } else {
      visual = ValueListenableBuilder<double>(
        valueListenable: nudge,
        builder: (BuildContext context, double nudgeValue, _) {
          if (nudgeValue > .01) {
            return buildWith(offset: Offset.zero, nudgeValue: nudgeValue);
          }
          return ValueListenableBuilder<Offset>(
            valueListenable: drag,
            builder: (BuildContext context, Offset offset, _) =>
                buildWith(offset: offset, nudgeValue: nudgeValue),
          );
        },
      );
    }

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
          child: Center(widthFactor: 1, child: visual),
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
