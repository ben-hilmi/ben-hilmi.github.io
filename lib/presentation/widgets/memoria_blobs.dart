import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';

/// Vite `AnimatedBlobs.jsx` karşılığı: arka planda yavaşça dönen/tıkan üç
/// radyal gradyan katmanı. `.blobs-container { position:fixed; inset:0;
/// z-index:0; pointer-events:none }`.
///
/// - `midnight` temasında renkler saate göre üretilir ve alfa 0.6 ile çarpılır.
/// - Diğer temalarda `ThemeExtras.blob1/2/3` (merkez, renk, yarıçap) kullanılır.
/// - Animasyonlar `ambientFluid1/2/3` keyframe'lerinin birebir karşılığıdır.
class MemoriaBlobs extends StatefulWidget {
  const MemoriaBlobs({super.key, required this.tokens});

  final ThemeTokens tokens;

  /// Sonsuz animasyonları kapatır (testlerde `pumpAndSettle` takılmaz).
  ///
  /// Widget testleri ve golden üretimi bu bayrağı `false` yapar; üretimde
  /// varsayılan `true`. Ayrıca sistemin "animasyonları kapat" erişilebilirlik
  /// ayarı (`MediaQuery.disableAnimations`) saygı görür.
  static bool animationsEnabled = true;

  @override
  State<MemoriaBlobs> createState() => _MemoriaBlobsState();
}

class _MemoriaBlobsState extends State<MemoriaBlobs>
    with TickerProviderStateMixin {
  late final AnimationController _c1;
  late final AnimationController _c2;
  late final AnimationController _c3;
  bool _animating = false;

  @override
  void initState() {
    super.initState();
    _c1 = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 25),
    );
    _c2 = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 28),
    );
    _c3 = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool enabled =
        MemoriaBlobs.animationsEnabled &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    _syncAnimations(enabled);
  }

  void _syncAnimations(bool enabled) {
    _animating = enabled;
    // Yalnızca gerçekten bir `_BlobLayer` kullanan kontrolcüler döner;
    // `extras.blobN == null` olan temalarda boş kontrolcüler çalışmaz.
    final Set<AnimationController> active = _layers()
        .map((_BlobLayer layer) => layer.controller)
        .toSet();
    for (final AnimationController controller in <AnimationController>[
      _c1,
      _c2,
      _c3,
    ]) {
      final bool shouldRun = enabled && active.contains(controller);
      if (shouldRun) {
        if (!controller.isAnimating) controller.repeat(reverse: true);
      } else if (controller.isAnimating) {
        controller.stop();
      }
    }
  }

  @override
  void didUpdateWidget(covariant MemoriaBlobs oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Tema değişince katman kümesi değişebilir; çalışan kontrolcüleri yeniden
    // değerlendir (enabled durumu aynı kalsa bile).
    _syncAnimations(_animating);
  }

  @override
  void dispose() {
    _c1.dispose();
    _c2.dispose();
    _c3.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<_BlobLayer> layers = _layers();
    return ExcludeSemantics(
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            for (final _BlobLayer layer in layers)
              RepaintBoundary(child: layer),
          ],
        ),
      ),
    );
  }

  List<_BlobLayer> _layers() {
    if (widget.tokens.id == 'midnight') {
      final _BlobColors c = _midnightColors(DateTime.now().hour);
      return <_BlobLayer>[
        _BlobLayer(
          controller: _c1,
          center: const Alignment(-0.6, -0.4),
          radius: 0.55,
          color: c.c1,
          keyframes: _fluid1,
        ),
        _BlobLayer(
          controller: _c2,
          center: const Alignment(0.6, 0.4),
          radius: 0.50,
          color: c.c2,
          keyframes: _fluid2,
        ),
        _BlobLayer(
          controller: _c3,
          center: const Alignment(0.2, -0.7),
          radius: 0.45,
          color: c.c3,
          keyframes: _fluid3,
        ),
      ];
    }
    final ThemeExtras extras = widget.tokens.extras;
    return <_BlobLayer>[
      if (extras.blob1 != null)
        _BlobLayer.fromSpec(
          controller: _c1,
          spec: extras.blob1!,
          keyframes: _fluid1,
        ),
      if (extras.blob2 != null)
        _BlobLayer.fromSpec(
          controller: _c2,
          spec: extras.blob2!,
          keyframes: _fluid2,
        ),
      if (extras.blob3 != null)
        _BlobLayer.fromSpec(
          controller: _c3,
          spec: extras.blob3!,
          keyframes: _fluid3,
        ),
    ];
  }
}

/// Vite `AnimatedBlobs.jsx:13-48`: `midnight` temasında saate göre renkler,
/// alfa `opacityMult = 0.6` ile çarpılır.
_BlobColors _midnightColors(int hour) {
  final List<List<double>> base;
  if (hour >= 6 && hour < 12) {
    base = <List<double>>[
      <double>[255, 160, 0, 0.25],
      <double>[255, 112, 67, 0.22],
      <double>[255, 235, 59, 0.2],
    ];
  } else if (hour >= 18 && hour < 24) {
    base = <List<double>>[
      <double>[103, 58, 183, 0.32],
      <double>[63, 81, 181, 0.28],
      <double>[0, 188, 212, 0.18],
    ];
  } else if (hour >= 12 && hour < 18) {
    base = <List<double>>[
      <double>[233, 30, 99, 0.22],
      <double>[33, 150, 243, 0.22],
      <double>[156, 39, 176, 0.18],
    ];
  } else {
    base = <List<double>>[
      <double>[26, 35, 126, 0.38],
      <double>[74, 20, 140, 0.32],
      <double>[0, 10, 30, 0.45],
    ];
  }
  Color to(double r, double g, double b, double a) => Color.fromRGBO(
    r.round(),
    g.round(),
    b.round(),
    double.parse((a * 0.6).toStringAsFixed(3)),
  );
  return _BlobColors(
    to(base[0][0], base[0][1], base[0][2], base[0][3]),
    to(base[1][0], base[1][1], base[1][2], base[1][3]),
    to(base[2][0], base[2][1], base[2][2], base[2][3]),
  );
}

class _BlobColors {
  const _BlobColors(this.c1, this.c2, this.c3);
  final Color c1;
  final Color c2;
  final Color c3;
}

/// Tek bir CSS keyframe durağı: `%`, `translate`, `scale`, `rotate`.
class _KeyStop {
  const _KeyStop(this.t, this.dx, this.dy, this.scale, this.rotateDeg);
  final double t;
  final double dx;
  final double dy;
  final double scale;
  final double rotateDeg;
}

// ambientFluid1: 0 → 33% → 66% → 100%
const List<_KeyStop> _fluid1 = <_KeyStop>[
  _KeyStop(0, 0, 0, 1, 0),
  _KeyStop(0.33, 30, -50, 1.15, 120),
  _KeyStop(0.66, -20, 20, 0.9, 240),
  _KeyStop(1, 0, 0, 1, 360),
];

// ambientFluid2: 0 → 50% → 100%
const List<_KeyStop> _fluid2 = <_KeyStop>[
  _KeyStop(0, 0, 0, 1, 0),
  _KeyStop(0.5, -40, 40, 1.2, -180),
  _KeyStop(1, 0, 0, 1, -360),
];

// ambientFluid3: 0 → 40% → 80% → 100%
const List<_KeyStop> _fluid3 = <_KeyStop>[
  _KeyStop(0, 0, 0, 1, 0),
  _KeyStop(0.4, 50, 20, 0.85, 90),
  _KeyStop(0.8, -30, -40, 1.1, 270),
  _KeyStop(1, 0, 0, 1, 360),
];

/// CSS keyframe dizisini `t` (0..1) anında lineer interpolasyonla uygular.
class _BlobLayer extends StatelessWidget {
  const _BlobLayer({
    required this.controller,
    required this.center,
    required this.radius,
    required this.color,
    required this.keyframes,
  });

  _BlobLayer.fromSpec({
    required this.controller,
    required BlobSpec spec,
    required this.keyframes,
  }) : center = Alignment(spec.center.dx * 2 - 1, spec.center.dy * 2 - 1),
       radius = spec.radiusFraction,
       color = spec.color;

  final AnimationController controller;
  final Alignment center;
  final double radius;
  final Color color;
  final List<_KeyStop> keyframes;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, _) {
        final _KeyStop s = _sample(controller.value);
        final Matrix4 matrix = Matrix4.identity()
          ..translateByDouble(s.dx, s.dy, 0, 1)
          ..scaleByDouble(s.scale, s.scale, 1.0, 1.0)
          ..rotateZ(s.rotateDeg * math.pi / 180);
        return Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: center,
                radius: radius,
                colors: <Color>[color, const Color(0x00000000)],
                stops: <double>[0, radius],
              ),
            ),
          ),
        );
      },
    );
  }

  _KeyStop _sample(double t) {
    if (t <= keyframes.first.t) return keyframes.first;
    for (int i = 0; i < keyframes.length - 1; i++) {
      final _KeyStop a = keyframes[i];
      final _KeyStop b = keyframes[i + 1];
      if (t <= b.t) {
        final double span = b.t - a.t;
        final double f = span == 0 ? 0 : (t - a.t) / span;
        return _KeyStop(
          t,
          a.dx + (b.dx - a.dx) * f,
          a.dy + (b.dy - a.dy) * f,
          a.scale + (b.scale - a.scale) * f,
          a.rotateDeg + (b.rotateDeg - a.rotateDeg) * f,
        );
      }
    }
    return keyframes.last;
  }
}
