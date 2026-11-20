import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/utils/motion.dart';

/// Vite `useDialog()` + ortak modal panelinin Flutter karşılığı.
///
/// - tam ekran scrim + `blur(6px)` (`modalOverlayLayout`)
/// - panel `maxWidth: 420`, `radius: 24`, `padding: 16`
/// - üst hizalı, safe-area ve klavye inset'lerine saygılı
/// - reduced-motion açıksa geçiş süresi sıfırlanır
Future<T?> showMemoriaDialog<T>({
  required BuildContext context,
  required ThemeTokens tokens,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  String? semanticLabel,
  double maxWidth = MemoriaGeometry.modalMaxWidth,
  AlignmentGeometry alignment = Alignment.topCenter,
}) {
  final ThemeExtras extras = tokens.extras;

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: semanticLabel ??
        MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: extras.modalOverlay,
    transitionDuration: motionDuration(context, MemoriaGeometry.modalIn),
    pageBuilder: (BuildContext context, Animation<double> animation,
        Animation<double> secondaryAnimation) {
      return BackdropFilter(
        filter: ImageFilter.blur(
            sigmaX: MemoriaGeometry.modalScrimBlur,
            sigmaY: MemoriaGeometry.modalScrimBlur),
        child: Material(
          color: Colors.transparent,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Vite modalOverlayLayout: arka plana dokunmak diyaloğu kapatır.
            // Şeffaf Material, ModalBarrier üzerine dokunmayı engellediği için
            // açıkça yakalanır.
            onTap:
                barrierDismissible ? () => Navigator.of(context).pop() : null,
            child: FadeTransition(
              opacity: animation,
              child: Semantics(
                label: semanticLabel,
                child: Align(
                  alignment: alignment,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      MediaQuery.paddingOf(context).top + 20,
                      16,
                      MediaQuery.viewInsetsOf(context).bottom + 16,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxWidth),
                      child: GestureDetector(
                        onTap: () {}, // panel içi dokunuşlar kapatmaz
                        child: _MemoriaPanel(
                          tokens: tokens,
                          child: Builder(builder: builder),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _MemoriaPanel extends StatelessWidget {
  const _MemoriaPanel({required this.tokens, required this.child});

  final ThemeTokens tokens;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeExtras extras = tokens.extras;
    final double radius = MemoriaGeometry.isCompact(MediaQuery.sizeOf(context))
        ? MemoriaGeometry.modalRadiusCompact
        : MemoriaGeometry.modalRadius;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(MemoriaGeometry.modalPadding),
      decoration: BoxDecoration(
        color: tokens.modalBg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: extras.modalBorder, width: 1),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: extras.modalShadow,
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: DefaultTextStyle(
        style: TextStyle(color: extras.modalText, fontFamily: 'Outfit'),
        child: child,
      ),
    );
  }
}
