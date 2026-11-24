import 'package:material_ui/material_ui.dart';

/// Google Material Symbols Rounded, 20 dp optical size, regular outline.
/// The bundled font contains these five codepoints.
abstract final class NavigationSymbols {
  static const String fontFamily = 'MemoriaMaterialSymbolsRounded';

  static const IconData settings = IconData(0xe8b8, fontFamily: fontFamily);
  static const IconData calendar = IconData(0xe935, fontFamily: fontFamily);
  static const IconData search = IconData(0xef7a, fontFamily: fontFamily);
  static const IconData summary = IconData(0xe241, fontFamily: fontFamily);
  static const IconData randomMemory = IconData(0xeb40, fontFamily: fontFamily);
}
