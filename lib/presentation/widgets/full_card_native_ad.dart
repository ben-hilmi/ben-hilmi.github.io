import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/motion.dart';
import '../../core/utils/swipe_threshold.dart';
import '../../domain/entities/ad_native.dart';
import '../../domain/services/full_card_ad_flow.dart';

typedef FullCardGestureCallback = void Function({
  required String id,
  required String action,
  String? direction,
  double progress,
  bool finish,
  int duration,
  bool settled,
});

/// Vite `FullNativeAdCard.jsx` + `FullCardAdContainer.java` karşılığı.
///
/// Reklam ayrı bir tam kart katmanıdır; tarih yalnızca bu kart kapatıldığında
/// işlenir. Android tarafındaki gesture yerine Flutter `Listener` kullanılır.
class FullCardNativeAd extends StatefulWidget {
  const FullCardNativeAd({
    super.key,
    required this.flow,
    required this.view,
    required this.tokens,
    required this.onGesture,
    this.closeLabel,
    this.language = 'tr',
  });

  final FullCardAdFlowState flow;
  final AdNativeView view;
  final ThemeTokens tokens;
  final FullCardGestureCallback onGesture;

  /// `null` ise [language] dilindeki "Kapat" kullanılır; çağıran taraf
  /// yerelleştirilmiş `style.dismissLabel` değerini geçmelidir.
  final String? closeLabel;
  final String language;

  @override
  State<FullCardNativeAd> createState() => _FullCardNativeAdState();
}

class _FullCardNativeAdState extends State<FullCardNativeAd>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<Offset> _offset = ValueNotifier<Offset>(Offset.zero);
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );

  int? _pointer;
  Offset? _start;
  String? _axis;
  String? _direction;
  bool _presented = false;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _settle.addListener(() {
      final double t = Curves.decelerate.transform(_settle.value);
      final Offset from = _settleTarget ?? Offset.zero;
      _offset.value = from * (1 - t);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _presented) return;
      _presented = true;
      widget.onGesture(id: widget.flow.slotId, action: 'presented');
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _settle.duration = motionDuration(
      context,
      _settle.duration ?? MemoriaGeometry.cardTransition,
    );
  }

  Offset? _settleTarget;

  @override
  void dispose() {
    _settle.dispose();
    _offset.dispose();
    super.dispose();
  }

  void _onDown(PointerDownEvent event) {
    if (_dismissing || _pointer != null) return;
    _pointer = event.pointer;
    _start = event.localPosition;
    _axis = null;
    _direction = null;
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer != _pointer || _start == null || _dismissing) return;
    final Offset start = _start!;
    final double dx = event.localPosition.dx - start.dx;
    final double dy = event.localPosition.dy - start.dy;
    if (_axis == null) {
      if (dx.abs() < SwipeThreshold.slop && dy.abs() < SwipeThreshold.slop) {
        return;
      }
      if ((dx.abs() - dy.abs()).abs() < 4) return;
      _axis = dx.abs() > dy.abs() ? 'horizontal' : 'vertical';
      final double travel = _axis == 'horizontal' ? dx : dy;
      _direction = travel < 0
          ? (_axis == 'horizontal' ? 'left' : 'up')
          : (_axis == 'horizontal' ? 'right' : 'down');
      widget.onGesture(
        id: widget.flow.slotId,
        action: 'start',
        direction: _direction,
      );
    }
    final double travel = _axis == 'horizontal' ? dx : dy;
    _direction = travel < 0
        ? (_axis == 'horizontal' ? 'left' : 'up')
        : (_axis == 'horizontal' ? 'right' : 'down');
    final double distance = _axis == 'horizontal'
        ? MediaQuery.sizeOf(context).width
        : MediaQuery.sizeOf(context).height;
    _offset.value = _axis == 'horizontal'
        ? Offset(travel, 0)
        : Offset(0, travel);
    widget.onGesture(
      id: widget.flow.slotId,
      action: 'move',
      direction: _direction,
      progress: travel.abs() / distance.clamp(1, double.infinity),
    );
  }

  void _onUp(PointerUpEvent event) {
    if (event.pointer != _pointer || _start == null) return;
    final double dx = event.localPosition.dx - _start!.dx;
    final double dy = event.localPosition.dy - _start!.dy;
    final double travel = _axis == 'horizontal' ? dx : dy;
    _pointer = null;
    _start = null;
    final bool finish =
        _axis != null &&
        (travel.abs() >= SwipeThreshold.notch) &&
        _direction != null;
    _animateOut(finish: finish, direction: _direction);
  }

  void _onCancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _start = null;
    _animateOut(finish: false, direction: _direction);
  }

  void _animateOut({required bool finish, required String? direction}) {
    if (_dismissing) return;
    _dismissing = true;
    final bool reduced = reduceMotion(context);
    final Size size = MediaQuery.sizeOf(context);
    final Offset target = finish
        ? (_axis == 'horizontal'
              ? Offset(direction == 'left' ? -size.width : size.width, 0)
              : Offset(0, direction == 'up' ? -size.height : size.height))
        : Offset.zero;
    final Duration duration = motionDuration(
      context,
      finish ? MemoriaGeometry.cardTransition : MemoriaGeometry.ghostTransition,
    );
    widget.onGesture(
      id: widget.flow.slotId,
      action: 'settle',
      direction: direction ?? 'left',
      progress: finish ? 1 : 0,
      finish: finish,
      duration: duration.inMilliseconds,
    );
    if (reduced) {
      _offset.value = target;
      _finishDismiss(finish, direction);
      return;
    }
    _settleTarget = target;
    _settle.duration = duration;
    _settle
        .forward(from: 0)
        .whenComplete(() => _finishDismiss(finish, direction));
  }

  void _finishDismiss(bool finish, String? direction) {
    if (!mounted) return;
    if (finish) {
      widget.onGesture(
        id: widget.flow.slotId,
        action: 'dismiss',
        direction: direction ?? 'left',
        settled: true,
      );
    } else {
      _dismissing = false;
    }
  }

  void _close() => _animateOut(finish: true, direction: 'forward');

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = widget.tokens;
    final Size size = MediaQuery.sizeOf(context);
    final String closeLabel =
        widget.closeLabel ?? AppStrings(widget.language).close;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _close();
      },
      child: Positioned.fill(
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onDown,
          onPointerMove: _onMove,
          onPointerUp: _onUp,
          onPointerCancel: _onCancel,
          child: ValueListenableBuilder<Offset>(
            valueListenable: _offset,
            builder: (BuildContext context, Offset offset, Widget? child) =>
                Transform.translate(offset: offset, child: child),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(MemoriaGeometry.modalRadius),
              child: Container(
                color: t.cardBgFocus,
                constraints: const BoxConstraints(
                  minHeight: AppConstants.nativeFullCardMinHeight,
                  minWidth: AppConstants.nativeFullCardMinWidth,
                ),
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: widget.view.build(
                        key: const Key('full_card_native_view'),
                        width: size.width,
                        height: size.height,
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Semantics(
                        button: true,
                        label: closeLabel,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: MemoriaGeometry.minimumTouchTarget,
                            minHeight: MemoriaGeometry.minimumTouchTarget,
                          ),
                          child: Material(
                            color: t.modalBg,
                            shape: CircleBorder(
                              side: BorderSide(color: t.extras.modalBorder),
                            ),
                            child: IconButton(
                              key: const Key('full_card_ad_close'),
                              tooltip: closeLabel,
                              icon: Icon(
                                Icons.close,
                                color: t.entryText,
                                size: 20,
                              ),
                              onPressed: _close,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
