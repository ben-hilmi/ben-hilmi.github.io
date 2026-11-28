import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoSheetRoute;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

import '../../core/constants/design_tokens.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/utils/motion.dart';
import '../../core/utils/presentation_preferences.dart';
import '../utils/home_deck_layout.dart';

/// Vite `useDialog()` + ortak modal panelinin Flutter karşılığı.
///
/// - telefon/tablette Android bottom sheet, iOS sheet (A20)
/// - geniş pencere ve web'de tam ekran scrim + `blur(6px)` üst panel
/// - panel `maxWidth: 420`, `radius: 24`, `padding: 16`
/// - safe-area ve klavye inset'lerine saygılı; uzun içerik kaydırılabilir
/// - fade/hafif scale/slide girişi; reduced-motion açıksa süre sıfırlanır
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

  if (_useSheetShell(context)) {
    Widget sheetContent(BuildContext ctx, ScrollController? controller) =>
        _sheetContent<T>(
          context: ctx,
          controller: controller,
          tokens: tokens,
          watchTokens: watchTokens,
          builder: builder,
          label: label,
          maxWidth: maxWidth,
        );

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // Do not use `showCupertinoSheet`: it pushes to the root navigator,
      // while the lock screen deliberately displays over an overlay Navigator.
      return Navigator.of(context).push<T>(
        CupertinoSheetRoute<T>(
          scrollableBuilder: (BuildContext ctx, ScrollController controller) =>
              sheetContent(ctx, controller),
          enableDrag: barrierDismissible,
          showDragHandle: barrierDismissible,
        ),
      );
    }

    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: extras.modalOverlay,
      barrierLabel: label,
      isDismissible: barrierDismissible,
      enableDrag: barrierDismissible,
      showDragHandle: barrierDismissible,
      sheetAnimationStyle: AnimationStyle(
        duration: motionDuration(context, MemoriaGeometry.modalIn),
      ),
      builder: (BuildContext ctx) => sheetContent(ctx, null),
    );
  }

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

/// A20 — masaüstü üç panelli düzen ve web mevcut üst paneli korur; yalnızca
/// gerçek mobil kabuklarda bottom/iOS sheet kullanılır.
bool _useSheetShell(BuildContext context) {
  if (kIsWeb) return false;
  if (MediaQuery.sizeOf(context).width >=
      HomeDeckLayout.desktopChromeMinWidth) {
    return false;
  }
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}

Widget _sheetContent<T>({
  required BuildContext context,
  required ScrollController? controller,
  required ThemeTokens tokens,
  required ThemeTokens Function(BuildContext context)? watchTokens,
  required WidgetBuilder builder,
  required String label,
  required double maxWidth,
}) {
  return ValueListenableBuilder<ThemeTokens?>(
    valueListenable: PresentationPreferences.themePreview,
    child: Builder(builder: builder),
    builder: (context, preview, child) {
      final ThemeTokens? watchedTokens = watchTokens?.call(context);
      final ThemeTokens effective = preview ?? watchedTokens ?? tokens;
      final Widget panel = _MemoriaPanel(
        tokens: effective,
        bottomOnly: true,
        child: child!,
      );
      final double horizontalInset =
          MediaQuery.paddingOf(context).horizontal +
          MemoriaGeometry.modalPadding;
      return SingleChildScrollView(
        controller: controller,
        padding: EdgeInsets.fromLTRB(
          horizontalInset,
          MemoriaGeometry.modalPadding,
          horizontalInset,
          MediaQuery.viewInsetsOf(context).bottom +
              MemoriaGeometry.modalPadding,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            // Yüksekliğe sınır koymayın: takvim/review gibi uzun paneller
            // `SingleChildScrollView` içinde kaydırılır; sabit maxHeight
            // iç Column'ı sıkıştırıp taşmaya yol açıyordu.
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: GestureDetector(
              onTap: () {},
              child: Semantics(
                container: true,
                label: label,
                child: watchTokens == null
                    ? panel
                    : Theme(data: effective.toThemeData(), child: panel),
              ),
            ),
          ),
        ),
      );
    },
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
  const _MemoriaPanel({
    required this.tokens,
    required this.child,
    this.bottomOnly = false,
  });

  final ThemeTokens tokens;
  final Widget child;
  final bool bottomOnly;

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
        borderRadius: bottomOnly
            ? BorderRadius.vertical(top: Radius.circular(radius))
            : BorderRadius.circular(radius),
        border: Border.all(color: extras.modalBorder, width: 1),
        boxShadow: <BoxShadow>[MemoriaElevation.overlay(extras.modalShadow)],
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
