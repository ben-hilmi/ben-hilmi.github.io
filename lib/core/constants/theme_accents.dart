import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Vite `themeAccents.js` + `colorMath.js` birebir Dart portu.
///
/// Onboarding, satın alma ve reklam yüzeyleri tema aksanını buradan alır.
class ThemeAccents {
  ThemeAccents._();

  /// Tema → (core `color`, `strong`, opsiyonel `edge`, opsiyonel `foreground`).
  static const Map<String, _AccentSpec> _specs = <String, _AccentSpec>{
    'light': _AccentSpec(color: '#6d50ad', strong: '#513783'),
    'blossom': _AccentSpec(
      color: '#E85D88',
      strong: '#C94A73',
      foreground: '#AD3F64',
    ),
    'sage': _AccentSpec(color: '#A8B99F', strong: '#5D7863'),
    'dim': _AccentSpec(color: '#c8afff', strong: '#9b72d3', caret: '#ffffff'),
    'midnight': _AccentSpec(color: '#ffc850', strong: '#b87824'),
    'glass': _AccentSpec(
      color: '#946b31',
      strong: '#805c2a',
      edge: '#b88a45',
      foreground: '#8A6229',
      caret: 'rgba(39, 33, 24, 0.95)',
    ),
  };

  static _AccentSpec _accent(String theme) => _specs[theme] ?? _specs['dim']!;

  /// Vite `accentColor(theme, role)`.
  static Color accentColor(String theme, {String role = 'color'}) {
    final _AccentSpec a = _accent(theme);
    if (role == 'edge') return parse(a.edge ?? a.color);
    if (role == 'strong') return parse(a.strong);
    return parse(a.color);
  }

  /// Vite `accentAlpha(theme, alpha, role)`.
  static Color accentAlpha(
    String theme,
    double alpha, {
    String role = 'color',
  }) {
    final Color base = accentColor(theme, role: role);
    return base.withValues(alpha: alpha.clamp(0, 1));
  }

  /// Vite `accentForeground(theme)`.
  static Color accentForeground(String theme) {
    final _AccentSpec a = _accent(theme);
    return parse(a.foreground ?? a.color);
  }

  /// Vite `accentCaret(theme)`.
  static Color accentCaret(String theme) {
    final _AccentSpec a = _accent(theme);
    if (a.caret != null) return parse(a.caret!);
    return accentAlpha(theme, .9);
  }

  /// Vite `accentGradient(theme)`.
  static LinearGradient accentGradient(String theme) {
    final _AccentSpec a = _accent(theme);
    return LinearGradient(
      begin: const Alignment(-0.5, -0.5),
      end: const Alignment(0.5, 0.5),
      colors: <Color>[parse(a.edge ?? a.color), parse(a.strong)],
    );
  }

  /// Vite `parseColor` sonucunu `Color`'a çevirir.
  static Color parse(String value) {
    final List<double> c = parseColor(value);
    return Color.fromRGBO(c[0].round(), c[1].round(), c[2].round(), c[3]);
  }

  /// Vite `accessibleAccentFill(theme)`.
  static AccessibleAccentFill accessibleAccentFill(String theme) {
    final String key = _specs.containsKey(theme) ? theme : 'dim';
    final AccessibleAccentFill? cached = _accessibleFillCache[key];
    if (cached != null) return cached;
    final _AccentSpec a = _accent(theme);
    final Color start = parse(a.edge ?? a.color);
    final Color end = parse(a.strong);
    const Color white = Color(0xFFFFFFFF);
    const Color dark = Color(0xFF16120B);

    double minimum(Color fg, Color s, Color e) {
      double best = double.infinity;
      for (int i = 0; i <= 20; i++) {
        final double r = contrastRatio(fg, mixColors(s, e, i / 20));
        if (r < best) best = r;
      }
      return best;
    }

    final Color color = minimum(white, start, end) >= minimum(dark, start, end)
        ? white
        : dark;
    final Color target = color == white ? const Color(0xFF000000) : white;

    Color first = start;
    Color last = end;
    for (int step = 0; step <= 100; step++) {
      first = mixColors(start, target, 1 - step / 100);
      last = mixColors(end, target, 1 - step / 100);
      if (minimum(color, first, last) >= 4.5) break;
    }
    final AccessibleAccentFill result = AccessibleAccentFill(
      color: color,
      start: first,
      end: last,
    );
    _accessibleFillCache[key] = result;
    return result;
  }
}

class _AccentSpec {
  const _AccentSpec({
    required this.color,
    required this.strong,
    this.edge,
    this.foreground,
    this.caret,
  });

  final String color;
  final String strong;
  final String? edge;
  final String? foreground;
  final String? caret;
}

class AccessibleAccentFill {
  const AccessibleAccentFill({
    required this.color,
    required this.start,
    required this.end,
  });

  final Color color;
  final Color start;
  final Color end;
}

final RegExp _hexColorPattern = RegExp(
  r'^#([\da-f]{3,4}|[\da-f]{6}|[\da-f]{8})$',
  caseSensitive: false,
);

final RegExp _rgbColorPattern = RegExp(
  r'^rgba?\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)(?:\s*,\s*([\d.]+))?\s*\)$',
  caseSensitive: false,
);

/// `accessibleAccentFill` hesabı tema başına bir kez yapılır (20×101 kontrast
/// ölçümü her çağrıda tekrarlanmaz).
final Map<String, AccessibleAccentFill> _accessibleFillCache =
    <String, AccessibleAccentFill>{};

/// Vite `parseColor` — `#rgb`, `#rgba`, `#rrggbb`, `#rrggbbaa`, `rgb()`, `rgba()`.
List<double> parseColor(String value) {
  final String text = value.trim();
  if (text == 'transparent') return <double>[0, 0, 0, 0];
  final RegExpMatch? hm = _hexColorPattern.firstMatch(text);
  if (hm != null) {
    String h = hm.group(1)!;
    if (h.length < 5) {
      h = h.split('').map((String c) => '$c$c').join();
    }
    final List<double> out = <double>[
      int.parse(h.substring(0, 2), radix: 16).toDouble(),
      int.parse(h.substring(2, 4), radix: 16).toDouble(),
      int.parse(h.substring(4, 6), radix: 16).toDouble(),
    ];
    out.add(h.length == 8 ? int.parse(h.substring(6), radix: 16) / 255 : 1);
    return out;
  }
  final RegExpMatch? rm = _rgbColorPattern.firstMatch(text);
  if (rm != null) {
    return <double>[
      double.parse(rm.group(1)!),
      double.parse(rm.group(2)!),
      double.parse(rm.group(3)!),
      rm.group(4) == null ? 1 : double.parse(rm.group(4)!),
    ];
  }
  throw ArgumentError('Unsupported concrete colour: $value');
}

double _clamp01(double value) => value.clamp(0, 1);

/// Vite `mixColors(first, second, weight)`.
Color mixColors(Color first, Color second, double weight) {
  final List<double> a = <double>[
    (first.r * 255.0).round().clamp(0, 255).toDouble(),
    (first.g * 255.0).round().clamp(0, 255).toDouble(),
    (first.b * 255.0).round().clamp(0, 255).toDouble(),
    (first.a * 255.0).round().clamp(0, 255) / 255,
  ];
  final List<double> b = <double>[
    (second.r * 255.0).round().clamp(0, 255).toDouble(),
    (second.g * 255.0).round().clamp(0, 255).toDouble(),
    (second.b * 255.0).round().clamp(0, 255).toDouble(),
    (second.a * 255.0).round().clamp(0, 255) / 255,
  ];
  final double w = _clamp01(weight);
  final double alpha = a[3] * w + b[3] * (1 - w);
  final List<double> rgb = <double>[
    for (int i = 0; i < 3; i++)
      alpha == 0 ? 0 : (a[i] * a[3] * w + b[i] * b[3] * (1 - w)) / alpha,
  ];
  return Color.fromRGBO(
    rgb[0].round(),
    rgb[1].round(),
    rgb[2].round(),
    _clamp01(alpha),
  );
}

/// Vite `contrastRatio(first, second)`.
double contrastRatio(Color first, Color second) {
  double lum(Color c) {
    final List<double> parts =
        <double>[
          (c.r * 255.0).round().clamp(0, 255) / 255,
          (c.g * 255.0).round().clamp(0, 255) / 255,
          (c.b * 255.0).round().clamp(0, 255) / 255,
        ].map((double x) {
          return x <= .04045
              ? x / 12.92
              : math.pow((x + .055) / 1.055, 2.4).toDouble();
        }).toList();
    return parts[0] * .2126 + parts[1] * .7152 + parts[2] * .0722;
  }

  final double a = lum(first);
  final double b = lum(second);
  final double hi = math.max(a, b) + .05;
  final double lo = math.min(a, b) + .05;
  return hi / lo;
}
