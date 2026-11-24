import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/utils/motion.dart';
import '../../core/utils/presentation_preferences.dart';

/// Vite `useDialog()` + ortak modal panelinin Flutter karşılığı.
///
/// - tam ekran scrim + `blur(6px)` (`modalOverlayLayout`)
/// - panel `maxWidth: 420`, `radius: 24`, `padding: 16`
/// - üst hizalı, safe-area ve klavye inset'lerine saygılı
/// - fade + hafif scale/slide girişi; reduced-motion açıksa süre sıfırlanır
/// - ekran okuyucular için panel bir `container` olarak tanıtılır
Future<T?> showMemoriaDialog<T>({
  required BuildContext context,
  required ThemeTokens tokens,
  required WidgetBuilder builder,
  ThemeTokens Function(BuildContext context)? watchTokens,
  bool barrierDismissible = true,
  String? semanticLabel,
  double maxWidth = MemoriaGeometry.modalMaxWidth,
  AlignmentGeometry alignment = Alignment.topCenter,
}) {
  final ThemeExtras extras = tokens.extras;
  final String label =
      semanticLabel ??
      MaterialLocalizations.of(context).modalBarrierDismissLabel;

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: label,
    barrierColor: watchTokens == null
        ? extras.modalOverlay
        : Colors.transparent,
    transitionDuration: motionDuration(context, MemoriaGeometry.modalIn),
    pageBuilder:
        (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: motionCurve(context, smoothOutCurve),
            reverseCurve: motionCurve(context, Curves.easeIn),
          );
          final double horizontalInset =
              MediaQuery.paddingOf(context).horizontal +
              MemoriaGeometry.modalPadding;

          return ValueListenableBuilder<ThemeTokens?>(
            valueListenable: PresentationPreferences.themePreview,
            child: Builder(builder: builder),
            builder: (context, preview, child) {
              final ThemeTokens? watchedTokens = watchTokens?.call(context);
              final ThemeTokens effective = preview ?? watchedTokens ?? tokens;
              final Widget panel = _MemoriaPanel(
                tokens: effective,
                child: child!,
              );
              return BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: MemoriaGeometry.modalScrimBlur,
                  sigmaY: MemoriaGeometry.modalScrimBlur,
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (watchTokens != null)
                      FadeTransition(
                        opacity: curved,
                        child: ColoredBox(
                          key: const Key('live_dialog_scrim'),
                          color: effective.extras.modalOverlay,
                        ),
                      ),
                    Material(
                      color: Colors.transparent,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: barrierDismissible
                            ? () => Navigator.of(context).pop()
                            : null,
                        child: FadeTransition(
                          opacity: curved,
                          child: _ModalEntrance(
                            animation: curved,
                            child: Semantics(
                              container: true,
                              label: label,
                              child: Align(
                                alignment: alignment,
                                child: SingleChildScrollView(
                                  padding: EdgeInsets.fromLTRB(
                                    horizontalInset,
                                    MediaQuery.paddingOf(context).top + 20,
                                    horizontalInset,
                                    MediaQuery.viewInsetsOf(context).bottom +
                                        MemoriaGeometry.modalPadding,
                                  ),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: maxWidth,
                                    ),
                                    child: GestureDetector(
                                      onTap: () {},
                                      child: watchTokens == null
                                          ? panel
                                          : Theme(
                                              data: effective.toThemeData(),
                                              child: panel,
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
  );
}

/// Alt yüzey (bottom sheet) için aynı tema ve hareket kurallarını uygular.
///
/// İşlevsel akışı değiştirmez; yalnızca standart Material sheet'ini uygulama
/// token'larına bağlar. `maxHeight` ekranın [MemoriaGeometry.sheetMaxHeightFraction]
/// kadarıyla sınırlıdır ve klavye inset'i aşılmaz.
Future<T?> showMemoriaBottomSheet<T>({
  required BuildContext context,
  required ThemeTokens tokens,
  required WidgetBuilder builder,
  String? semanticLabel,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    isScrollControlled: true,
    backgroundColor: tokens.modalBg,
    barrierColor: tokens.extras.modalOverlay,
    constraints: BoxConstraints(
      maxHeight:
          MediaQuery.sizeOf(context).height *
          MemoriaGeometry.sheetMaxHeightFraction,
    ),
    builder: (BuildContext context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Semantics(
        container: true,
        label: semanticLabel,
        child: SafeArea(top: false, child: Builder(builder: builder)),
      ),
    ),
  );
}

class _ModalEntrance extends StatelessWidget {
  const _ModalEntrance({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (BuildContext context, Widget? child) {
        final double t = animation.value;
        return Transform.translate(
          offset: Offset(0, (1 - t) * 14),
          child: Transform.scale(scale: 0.97 + 0.03 * t, child: child),
        );
      },
    );
  }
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
      key: const Key('memoria_dialog_panel'),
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
        style: Theme.of(context).textTheme.bodyMedium!
            .copyWith(color: extras.modalText, fontFamily: 'Outfit'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[child],
        ),
      ),
    );
  }
}
