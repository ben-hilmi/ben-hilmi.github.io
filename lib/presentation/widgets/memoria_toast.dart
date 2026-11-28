import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/semantic_colors.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/utils/motion.dart';

/// Vite `Toast.jsx` + `useToast()` karşılığı.
///
/// - Alt konum: `calc(safe-area + 92px)`
/// - Genişlik: `min(360px, 88vw)`
/// - Tema bazlı yüzey/kabuk/gölge; tür bazlı ikon kabarcığı
/// - `neutral` + `action` varsa kompakt kapsül ve "Geri al" düğmesi
enum MemoriaToastType { success, error, warning, info, neutral }

class MemoriaToastData {
  const MemoriaToastData({
    required this.id,
    required this.message,
    required this.type,
    required this.duration,
    this.actionLabel,
    this.onAction,
  });

  final String id;
  final String message;
  final MemoriaToastType type;
  final Duration duration;
  final String? actionLabel;
  final VoidCallback? onAction;
}

/// Toast kuyruğunu yöneten basit denetleyici.
class MemoriaToastController extends ChangeNotifier {
  final List<MemoriaToastData> _toasts = <MemoriaToastData>[];
  final Map<String, Timer> _timers = <String, Timer>{};
  int _seq = 0;

  List<MemoriaToastData> get toasts =>
      List<MemoriaToastData>.unmodifiable(_toasts);

  void show(
    String message, {
    MemoriaToastType type = MemoriaToastType.info,
    Duration duration = const Duration(milliseconds: 2800),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final String id =
        'toast_${_seq++}_${DateTime.now().microsecondsSinceEpoch}';
    _toasts.add(
      MemoriaToastData(
        id: id,
        message: message,
        type: type,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
      ),
    );
    notifyListeners();
    _timers[id] = Timer(duration, () => dismiss(id));
  }

  void dismiss(String id) {
    _timers.remove(id)?.cancel();
    final int before = _toasts.length;
    _toasts.removeWhere((MemoriaToastData toast) => toast.id == id);
    if (_toasts.length != before) notifyListeners();
  }

  @override
  void dispose() {
    for (final Timer timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _toasts.clear();
    super.dispose();
  }
}

/// Toast kanalını ağaç üzerinden paylaşır.
///
/// Tek denetleyici uygulama kökünde tutulur; ana ekran, ayarlar ve migrasyon
/// aynı kuyruğa yazar. Böylece `ScaffoldMessenger` ile ikinci bir kanal oluşmaz.
class MemoriaToastScope extends InheritedNotifier<MemoriaToastController> {
  const MemoriaToastScope({
    super.key,
    required MemoriaToastController controller,
    required super.child,
  }) : super(notifier: controller);

  static MemoriaToastController of(BuildContext context) {
    final MemoriaToastScope? scope = context
        .dependOnInheritedWidgetOfExactType<MemoriaToastScope>();
    assert(scope != null, 'MemoriaToastScope uygulama kökünde kurulmalıdır');
    return scope!.notifier!;
  }

  static void show(
    BuildContext context,
    String message, {
    MemoriaToastType type = MemoriaToastType.info,
  }) => of(context).show(message, type: type);
}

/// Toast katmanını çizen host. `Stack` içinde en üstte konumlandırılmalıdır.
class MemoriaToastHost extends StatelessWidget {
  const MemoriaToastHost({
    super.key,
    required this.controller,
    required this.tokens,
  });

  final MemoriaToastController controller;
  final ThemeTokens tokens;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, _) {
        final List<MemoriaToastData> toasts = controller.toasts;
        if (toasts.isEmpty) return const SizedBox.shrink();
        final double width =
            MediaQuery.sizeOf(context).width *
                    MemoriaGeometry.noticeWidthFraction <
                MemoriaGeometry.noticeMaxWidth
            ? MediaQuery.sizeOf(context).width *
                  MemoriaGeometry.noticeWidthFraction
            : MemoriaGeometry.noticeMaxWidth;
        return Positioned(
          left: 0,
          right: 0,
          bottom:
              MediaQuery.paddingOf(context).bottom +
              MemoriaGeometry.noticeBottomInset,
          // Host uygulama Navigator'ının dışında da kurulabildiği için
          // InkWell için Material atağı burada sağlanır.
          child: Material(
            type: MaterialType.transparency,
            child: IgnorePointer(
              ignoring: false,
              child: Center(
                child: SizedBox(
                  width: width,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      for (final MemoriaToastData toast in toasts)
                        Padding(
                          key: ValueKey<String>(toast.id),
                          padding: const EdgeInsets.only(top: 8),
                          child: AnimatedSwitcher(
                            duration: motionDuration(
                              context,
                              MemoriaGeometry.toastIn,
                            ),
                            switchInCurve: motionCurve(context, smoothOutCurve),
                            switchOutCurve: motionCurve(
                              context,
                              smoothOutCurve,
                            ),
                            transitionBuilder:
                                (Widget child, Animation<double> animation) =>
                                    FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    ),
                            child: _ToastCard(
                              key: ValueKey<String>('card_${toast.id}'),
                              toast: toast,
                              tokens: tokens,
                              onDismiss: () => controller.dismiss(toast.id),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ToastCard extends StatelessWidget {
  const _ToastCard({
    super.key,
    required this.toast,
    required this.tokens,
    required this.onDismiss,
  });

  final MemoriaToastData toast;
  final ThemeTokens tokens;
  final VoidCallback onDismiss;

  _ToastVisual get _visual => _ToastVisual.forType(tokens, toast.type);

  @override
  Widget build(BuildContext context) {
    final _ToastVisual visual = _visual;
    final bool compact =
        toast.type == MemoriaToastType.neutral && toast.actionLabel != null;
    final double radius = compact
        ? MemoriaGeometry.modalRadiusCompact * .7
        : MemoriaGeometry.modalRadiusCompact * .9;
    return Semantics(
      container: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: tokens.modalBlur,
            sigmaY: tokens.modalBlur,
          ),
          child: Container(
            width: compact ? 260 : double.infinity,
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6)
                : const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: tokens.modalBg,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: tokens.accentBorder),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: tokens.extras.modalShadow,
                  blurRadius: MemoriaGeometry.modalRadius,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
              children: <Widget>[
                Container(
                  width: compact ? 24 : 28,
                  height: compact ? 24 : 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: visual.bubble,
                  ),
                  alignment: Alignment.center,
                  child: ExcludeSemantics(
                    child: Icon(visual.icon, size: 15, color: visual.accent),
                  ),
                ),
                SizedBox(width: compact ? 10 : 12),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      toast.message,
                      style: TextStyle(
                        color: tokens.entryText,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
                if (toast.actionLabel != null) ...<Widget>[
                  const SizedBox(width: 10),
                  Semantics(
                    button: true,
                    label: toast.actionLabel!,
                    child: InkWell(
                      onTap: () {
                        onDismiss();
                        toast.onAction?.call();
                      },
                      borderRadius: BorderRadius.circular(
                        MemoriaGeometry.modalRadiusCompact * .5,
                      ),
                      child: Container(
                        constraints: const BoxConstraints(
                          minHeight: MemoriaGeometry.minimumTouchTarget,
                          minWidth: MemoriaGeometry.minimumTouchTarget,
                        ),
                        alignment: Alignment.center,
                        padding: compact
                            ? const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              )
                            : const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                        decoration: BoxDecoration(
                          color: visual.actionBg,
                          borderRadius: BorderRadius.circular(
                            MemoriaGeometry.modalRadiusCompact * .5,
                          ),
                          border: Border.all(color: tokens.accentBorder),
                        ),
                        child: Text(
                          toast.actionLabel!,
                          style: TextStyle(
                            color: visual.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToastVisual {
  const _ToastVisual({
    required this.accent,
    required this.bubble,
    required this.actionBg,
    required this.icon,
  });

  final Color accent;
  final Color bubble;
  final Color actionBg;
  final IconData icon;

  static _ToastVisual forType(ThemeTokens tokens, MemoriaToastType type) {
    switch (type) {
      case MemoriaToastType.success:
        final Color accent = MemoriaSemanticColors.success(tokens.id);
        return _ToastVisual(
          accent: accent,
          bubble: accent.withValues(alpha: 0.15),
          actionBg: accent.withValues(alpha: 0.15),
          icon: Icons.check_rounded,
        );
      case MemoriaToastType.error:
        return _ToastVisual(
          accent: tokens.danger,
          bubble: tokens.danger.withValues(alpha: 0.15),
          actionBg: tokens.danger.withValues(alpha: 0.10),
          icon: Icons.close_rounded,
        );
      case MemoriaToastType.warning:
        final Color accent = MemoriaSemanticColors.warning(tokens.id);
        return _ToastVisual(
          accent: accent,
          bubble: accent.withValues(alpha: 0.15),
          actionBg: accent.withValues(alpha: 0.15),
          icon: Icons.priority_high_rounded,
        );
      case MemoriaToastType.neutral:
        return _ToastVisual(
          accent: tokens.entryText,
          bubble: tokens.isDark ? tokens.navBorder : tokens.entryBorder,
          actionBg: tokens.isDark ? tokens.navBorder : tokens.entryBorder,
          icon: Icons.info_outline_rounded,
        );
      case MemoriaToastType.info:
        return _ToastVisual(
          accent: tokens.foreground,
          bubble: tokens.highlight.withValues(alpha: 0.12),
          actionBg: tokens.highlight.withValues(alpha: 0.12),
          icon: Icons.info_outline_rounded,
        );
    }
  }
}
