import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../constants/theme_tokens.dart';

/// A26 — uygulamanın her kabuğu (startup, migrasyon, crash, ana akış) için
/// tek `AnnotatedRegion` kaynağı. Farklı bir `MaterialApp` altına geçildiğinde
/// sistem çubukları bir kare gecikmeden yeni temaya uyar.
Widget withSystemChrome(ThemeTokens tokens, Widget child) =>
    AnnotatedRegion<SystemUiOverlayStyle>(
      value: tokens.systemUiOverlayStyle,
      child: child,
    );
