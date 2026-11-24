import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/utils/date_labels.dart';
import '../../core/utils/motion.dart';

class DeckControlVisibility extends StatelessWidget {
  const DeckControlVisibility({
    super.key,
    required this.visible,
    required this.child,
  });

  final ValueListenable<bool>? visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ValueListenable<bool>? visibility = visible;
    if (visibility == null) return child;
    return ValueListenableBuilder<bool>(
      valueListenable: visibility,
      builder: (context, show, child) => ExcludeFocus(
        excluding: !show,
        child: IgnorePointer(
          ignoring: !show,
          child: AnimatedOpacity(
            opacity: show ? 1 : 0,
            duration: show
                ? motionDuration(context, const Duration(milliseconds: 380))
                : Duration.zero,
            curve: motionCurve(context, const Cubic(.16, 1, .3, 1)),
            child: child,
          ),
        ),
      ),
      child: child,
    );
  }
}

/// Bugüne dönüş kapsül FAB'ı.
class MorphFab extends StatefulWidget {
  const MorphFab({
    super.key,
    required this.tokens,
    required this.label,
    required this.todayWord,
    required this.returnWord,
    required this.dateKey,
    required this.onTap,
  });

  final ThemeTokens tokens;
  final String label;
  final String todayWord;
  final String returnWord;
  final String dateKey;
  final VoidCallback onTap;

  @override
  State<MorphFab> createState() => _MorphFabState();
}

class _MorphFabState extends State<MorphFab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curve;
  Timer? _collapseTimer;
  bool _hovered = false;
  bool _collapsedByTimer = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: MemoriaGeometry.fabMorphDuration,
      value: 1,
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: MemoriaGeometry.fabMorphCurve,
    );
    _armCollapse();
  }

  @override
  void didUpdateWidget(covariant MorphFab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dateKey != widget.dateKey) {
      _armCollapse();
      _sync();
    }
  }

  void _armCollapse() {
    _collapseTimer?.cancel();
    _collapsedByTimer = false;
    _collapseTimer = Timer(MemoriaGeometry.fabCollapseDelay, () {
      _collapsedByTimer = true;
      _sync();
    });
  }

  void _sync() {
    if (!mounted) return;
    if (_hovered || !_collapsedByTimer) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    _hovered = value;
    _sync();
  }

  @override
  void dispose() {
    _collapseTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  static double _nonNegative(double value) => value < 0 ? 0 : value;

  static double _opacity(double value) => value < 0
      ? 0
      : value > 1
      ? 1
      : value;

  Widget _label(double opacity, double dx, double maxWidth) {
    if (maxWidth <= 0) return const SizedBox.shrink();
    return Opacity(
      opacity: opacity,
      child: Transform.translate(
        offset: Offset(dx, 0),
        child: SizedBox(
          width: maxWidth,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Text(
                  widget.todayWord,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: widget.tokens.foreground,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    height: 1,
                    letterSpacing: 0,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.returnWord,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    // İkinci satırda opaklık düşürmek yerine daha düşük
                    // hiyerarşili AA-safe token kullanılır.
                    color: widget.tokens.secondaryText,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    height: 1,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.label,
      child: MouseRegion(
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: Material(
          color: widget.tokens.id == 'blossom'
              ? widget.tokens.entryBg
              : widget.tokens.cardBgFocus,
          borderRadius: BorderRadius.circular(MemoriaGeometry.fabRadius),
          child: InkWell(
            key: const Key('morph_fab_today'),
            borderRadius: BorderRadius.circular(MemoriaGeometry.fabRadius),
            onTap: widget.onTap,
            child: AnimatedBuilder(
              animation: _curve,
              builder: (BuildContext context, Widget? child) {
                final double t = _curve.value;
                final double width =
                    MemoriaGeometry.fabCollapsed +
                    (MemoriaGeometry.fabExpanded -
                            MemoriaGeometry.fabCollapsed) *
                        t;
                final double left = _nonNegative(
                  MemoriaGeometry.fabTextLeftPadding * t,
                );
                final double right = _nonNegative(
                  MemoriaGeometry.fabTextRightPadding * t,
                );
                final double gap = _nonNegative(MemoriaGeometry.fabTextGap * t);
                const double iconSize = 17;
                final double availableTextWidth = _nonNegative(
                  width -
                      2 * MemoriaGeometry.fabBorderWidth -
                      left -
                      right -
                      iconSize -
                      gap,
                );
                final double textWidth = math.min(
                  _nonNegative(MemoriaGeometry.fabTextMaxWidth * t),
                  availableTextWidth,
                );

                return Container(
                  height: MemoriaGeometry.fabHeight,
                  width: width,
                  padding: EdgeInsets.only(left: left, right: right),
                  alignment: Alignment.center,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      MemoriaGeometry.fabRadius,
                    ),
                    border: Border.all(
                      color: widget.tokens.accentBorder,
                      width: MemoriaGeometry.fabBorderWidth,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: widget.tokens.extras.sendShadow,
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        Icons.history_rounded,
                        size: iconSize,
                        color: widget.tokens.foreground,
                      ),
                      SizedBox(width: gap),
                      _label(_opacity(t), -5 + 5 * t, textWidth),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Gün kartının arkasında görünen komşu gün numarası.
class GhostDayIndicator extends StatelessWidget {
  const GhostDayIndicator({
    super.key,
    required this.date,
    required this.language,
    required this.tokens,
    this.compact = false,
  });

  final DateTime date;
  final String language;
  final ThemeTokens tokens;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final Widget number = Text(
      date.day.toString(),
      maxLines: 1,
      style: TextStyle(
        color: tokens.extras.ghostNum,
        fontSize: compact ? 13 : 34,
        fontWeight: compact ? FontWeight.w600 : FontWeight.w300,
        height: 1,
        fontFamily: 'Outfit',
      ),
    );
    if (compact) return FittedBox(fit: BoxFit.scaleDown, child: number);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        number,
        const SizedBox(height: 2),
        Text(
          DateLabels.weekday(date, language).toUpperCase(),
          style: TextStyle(
            color: tokens.extras.ghostLabel,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            fontFamily: 'Outfit',
          ),
        ),
      ],
    );
  }
}
