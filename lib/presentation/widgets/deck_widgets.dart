import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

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
///
/// Premium katman (25.11.2026, `docs/PARITY_CONTRACT.md` §9.1):
/// - gün sayısı değişince odometre gibi yuvarlanan rakamlar
///   (`reduceMotion` altında anında değişir, `MemoriaGeometry.ghostRoll`)
/// - kenar fade maskesi: içerik dış (ekran) kenarına doğru solar
/// - hafta sonunda etiket `t.highlight` tonuna geçer
/// - komşu gün farklı aydaysa etiket hafta günü yerine ay kısaltmasıdır
///   (`DateLabels.monthAbbrev`)
/// - anı göstergesi takvim `_countIndicator` diliyle (nokta / iki nokta / ✦)
/// - pasif rakam hafif blur ile çizilir; sürükleme `highlight`'ı (0..1)
///   blur'u kapatıp sayıyı `t.highlight` tonuna kaydırır ve glow verir
class GhostDayIndicator extends StatefulWidget {
  const GhostDayIndicator({
    super.key,
    required this.date,
    required this.language,
    required this.tokens,
    this.compact = false,
    this.monthContext = false,
    this.entryCount = 0,
    this.highlight = 0,
    this.rollLag = 0,
    this.fadeTowardRight = false,
  });

  final DateTime date;
  final String language;
  final ThemeTokens tokens;

  /// Dar olukta sayı küçülür ve etiket `ghostCompactLabelSize`e iner;
  /// kenar matematiği (`edge`) değişmez.
  final bool compact;

  /// Komşu gün farklı aydaysa etiket ay kısaltmasıdır (ay sınırı bağlamı).
  final bool monthContext;

  /// Komşu günün anı sayısı; takvim `_countIndicator` dili çizilir.
  final int entryCount;

  /// Sürükleme vurgusu (0..1): `t.highlight` tonu + glow.
  final double highlight;

  /// Stagger (0..1): bu gösterge yuvarlanmaya animasyonun kaçta başlasın.
  final double rollLag;

  /// Kenar fade'i hangi yöne (dış kenar) solsun; sol göstergede false.
  final bool fadeTowardRight;

  @override
  State<GhostDayIndicator> createState() => _GhostDayIndicatorState();
}

class _GhostDayIndicatorState extends State<GhostDayIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _roll;
  DateTime? _outgoing;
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
  void didUpdateWidget(GhostDayIndicator old) {
    super.didUpdateWidget(old);
    // Yalnız gün sayısı değişince yuvarlanır; yıl gezinmesinde (aynı gün
    // sayısı) etiket anında değişir, gereksiz hareket oluşmaz.
    if (old.date.day == widget.date.day) return;
    _outgoingForward = widget.date.isAfter(old.date);
    _outgoing = old.date;
    if (reduceMotion(context)) {
      _outgoing = null;
      return;
    }
    _roll.forward(from: 0).whenComplete(() {
      if (mounted && _outgoing != null) {
        setState(() => _outgoing = null);
      }
    });
  }

  @override
  void dispose() {
    _roll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _fadeEdges(_withRoll(_content(widget.date)));

  /// Verilen tarih için içerik. Kompakt modda sayı + küçük etiket satırı
  /// (daha önce yalnız sayıydı; ay/hafta sonu/anı bağlamı dar olukta da
  /// görünür kalır, yatay ölçüler değişmez).
  Widget _content(DateTime date) {
    final Widget number = _number(date);
    if (widget.compact) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FittedBox(fit: BoxFit.scaleDown, child: number),
          const SizedBox(height: 1),
          _label(date, small: true),
          if (widget.entryCount > 0) ...<Widget>[
            const SizedBox(height: 1),
            _memoryIndicator(),
          ],
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        number,
        const SizedBox(height: 2),
        _label(date),
        if (widget.entryCount > 0) ...<Widget>[
          const SizedBox(height: 3),
          _memoryIndicator(),
        ],
      ],
    );
  }

  Widget _number(DateTime date) {
    final ThemeTokens t = widget.tokens;
    final double emphasis = widget.highlight.clamp(0.0, 1.0);
    final Color base = t.extras.ghostNum;
    final Color color = emphasis <= 0
        ? base
        : Color.lerp(
                base,
                t.highlight,
                emphasis * MemoriaGeometry.ghostDragTint,
              ) ??
              base;
    // Pasif rakam hafif focus-dışıdır; sürükleme ilerlemesi arttıkça aynı
    // `highlight` eğrisi blur'u kapatır. `reduceMotion` altında net kalır.
    final double blur = reduceMotion(context)
        ? 0
        : MemoriaGeometry.ghostPassiveBlur * (1 - emphasis);
    return ImageFiltered(
      enabled: blur > .1,
      imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
      child: Text(
        date.day.toString(),
        maxLines: 1,
        style: TextStyle(
          color: color,
          fontSize: widget.compact ? 13 : 34,
          fontWeight: widget.compact ? FontWeight.w600 : FontWeight.w300,
          height: 1,
          fontFamily: 'Outfit',
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          shadows: emphasis <= 0
              ? null
              : <Shadow>[
                  Shadow(
                    color: t.highlight.withValues(alpha: .45 * emphasis),
                    blurRadius: MemoriaGeometry.ghostDragGlow * emphasis,
                  ),
                ],
        ),
      ),
    );
  }

  Widget _label(DateTime date, {bool small = false}) {
    final ThemeTokens t = widget.tokens;
    final bool crossMonth = widget.monthContext;
    final bool weekend = date.weekday >= DateTime.saturday;
    final String text =
        (crossMonth
                ? DateLabels.monthAbbrev(date.month, widget.language)
                : DateLabels.weekday(date, widget.language))
            .toUpperCase();
    return Text(
      text,
      maxLines: 1,
      style: TextStyle(
        // Hafta sonu vurgusu takvimin `t.highlight` ailesiyle aynı dil.
        color: !crossMonth && weekend ? t.highlight : t.extras.ghostLabel,
        fontSize: small ? MemoriaGeometry.ghostCompactLabelSize : 12,
        fontWeight: FontWeight.w600,
        letterSpacing: small ? 0.3 : 0.5,
        height: 1,
        fontFamily: 'Outfit',
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
  }

  /// Takvim `_countIndicator` dili: 1 nokta / 2 nokta / ≥4 ✦.
  Widget _memoryIndicator() {
    final Color color = widget.tokens.highlight;
    final int count = widget.entryCount;
    if (count >= 4) {
      return Text(
        '✦',
        key: const Key('deck_ghost_memory'),
        style: TextStyle(
          color: color,
          fontFamily: 'Outfit',
          fontSize: 9,
          height: 1,
        ),
      );
    }
    if (count >= 2) {
      return Row(
        key: const Key('deck_ghost_memory'),
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _dot(color, 4, 1),
          const SizedBox(width: 2.5),
          _dot(color, 4, .7),
        ],
      );
    }
    return _dot(color, 4.5, 1, key: const Key('deck_ghost_memory'));
  }

  Widget _dot(Color color, double size, double opacity, {Key? key}) =>
      Container(
        key: key,
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: opacity),
          shape: BoxShape.circle,
        ),
      );

  /// Odometre: çıkan içerik yukarı (ileri) kayarak söner, giren içerik
  /// alttan gelir; `rollLag` sağ göstergeyi hafif geciktirir (stagger).
  Widget _withRoll(Widget incoming) {
    final DateTime? outgoingDate = _outgoing;
    if (outgoingDate == null) return incoming;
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
            child: _content(outgoingDate),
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

  /// Kenar fade maskesi: dış (ekran) kenarı0'a, iç kenar tam opaklığa iner.
  Widget _fadeEdges(Widget child) {
    final bool toRight = widget.fadeTowardRight;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) => LinearGradient(
        begin: toRight ? Alignment.centerLeft : Alignment.centerRight,
        end: toRight ? Alignment.centerRight : Alignment.centerLeft,
        colors: const <Color>[
          Color(0xFFFFFFFF),
          Color(0xFFFFFFFF),
          Color(0x00FFFFFF),
        ],
        stops: <double>[0, 1 - MemoriaGeometry.ghostFadeOuter, 1],
      ).createShader(bounds),
      child: child,
    );
  }
}
