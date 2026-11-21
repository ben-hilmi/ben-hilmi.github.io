import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/journal_repository.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/utils/motion.dart';

/// Vite `StorageErrorNotice.jsx` karşılığı.
///
/// Alt ortada [MemoriaGeometry.noticeBottomInset], `min(noticeMaxWidth, noticeWidthFraction)`,
/// [MemoriaGeometry.modalRadiusCompact], hata metni ve "Tekrar dene" düğmesi.
class StorageErrorNotice extends StatelessWidget {
  const StorageErrorNotice({
    super.key,
    required this.backgroundColor,
    required this.textColor,
    required this.buttonColor,
    required this.shadowColor,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
    this.recoveryLabel,
    this.onRecovery,
  });

  final Color backgroundColor;
  final Color textColor;
  final Color buttonColor;
  final Color shadowColor;
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;
  final String? recoveryLabel;
  final VoidCallback? onRecovery;

  @override
  Widget build(BuildContext context) {
    final double width =
        MediaQuery.sizeOf(context).width * MemoriaGeometry.noticeWidthFraction <
            MemoriaGeometry.noticeMaxWidth
        ? MediaQuery.sizeOf(context).width * MemoriaGeometry.noticeWidthFraction
        : MemoriaGeometry.noticeMaxWidth;
    return Positioned(
      left: 0,
      right: 0,
      bottom:
          MediaQuery.paddingOf(context).bottom +
          MemoriaGeometry.noticeBottomInset,
      child: Center(
        child: Semantics(
          liveRegion: true,
          container: true,
          label: message,
          child: Container(
            key: const Key('storage_error_notice'),
            width: width,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(
                MemoriaGeometry.modalRadiusCompact,
              ),
              border: Border.all(color: textColor.withValues(alpha: 0.12)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: shadowColor,
                  blurRadius: MemoriaGeometry.modalRadius,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  message,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 8),
                if (onRecovery != null && recoveryLabel != null)
                  TextButton(
                    onPressed: onRecovery,
                    child: Text(
                      recoveryLabel!,
                      style: TextStyle(color: buttonColor),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Semantics(
                    button: true,
                    label: retryLabel,
                    child: TextButton(
                      key: const Key('storage_error_retry'),
                      onPressed: onRetry,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(
                          MemoriaGeometry.minimumTouchTarget,
                          MemoriaGeometry.minimumTouchTarget,
                        ),
                        foregroundColor: buttonColor,
                      ),
                      child: Text(
                        retryLabel,
                        style: TextStyle(color: buttonColor, fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Vite `setLightboxImg(entry.image)` akışı: verilen data URL'i tam ekran
/// lightbox olarak en üst overlay katmanına yerleştirir.
Future<void> showImageLightbox(BuildContext context, String data) async {
  final JournalRepository? repository = context.read<JournalRepository?>();
  if (repository is PhotoJournalRepository) {
    try {
      data = await repository.resolvePhoto(data);
    } on Object {
      data = '';
    }
  }
  if (!context.mounted) return;
  final OverlayState overlay = Overlay.of(context, rootOverlay: true);
  final ModalRoute<dynamic>? ownerRoute = ModalRoute.of(context);
  late OverlayEntry entry;
  bool closed = false;

  // Rota pop edilirse overlay girdisi kendiliğinden kaldırılmaz; rota
  // animasyonunu izleyerek lightbox'ı kapatıyoruz.
  AnimationStatusListener? routeListener;

  void close() {
    if (closed) return;
    closed = true;
    final AnimationStatusListener? listener = routeListener;
    if (listener != null) ownerRoute?.animation?.removeStatusListener(listener);
    if (entry.mounted) entry.remove();
  }

  routeListener = (AnimationStatus status) {
    if (status == AnimationStatus.dismissed ||
        status == AnimationStatus.completed) {
      close();
    }
  };

  entry = OverlayEntry(
    builder: (BuildContext _) => ImageLightbox(data: data, onClose: close),
  );
  overlay.insert(entry);
  final AnimationStatusListener listener = routeListener;
  ownerRoute?.animation?.addStatusListener(listener);
}

/// Vite `ImageLightbox.jsx` karşılığı: tam ekran siyah overlay, cam kapatma
/// düğmesi ve `InteractiveViewer` ile pinch/pan; çift dokunma 2.5x zoom.
class ImageLightbox extends StatefulWidget {
  const ImageLightbox({super.key, required this.data, required this.onClose});

  /// data URL veya saf base64.
  final String data;
  final VoidCallback onClose;

  @override
  State<ImageLightbox> createState() => _ImageLightboxState();
}

class _ImageLightboxState extends State<ImageLightbox> {
  final TransformationController _controller = TransformationController();
  bool _zoomed = false;

  /// Base64 çözümü pahalıdır; animasyon ve zoom sırasında her build'de
  /// tekrarlanmaz (data URL yalnızca değiştiğinde yeniden çözülür).
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = _decode(widget.data);
  }

  @override
  void didUpdateWidget(covariant ImageLightbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data != oldWidget.data) _bytes = _decode(widget.data);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static Uint8List? _decode(String value) {
    try {
      final int comma = value.indexOf(',');
      final String payload = value.startsWith('data:') && comma >= 0
          ? value.substring(comma + 1)
          : value;
      return base64Decode(payload);
    } catch (_) {
      return null;
    }
  }

  void _toggleZoom() {
    if (_zoomed) {
      _controller.value = Matrix4.identity();
      _zoomed = false;
    } else {
      _controller.value = Matrix4.identity()..scaleByDouble(2.5, 2.5, 1.0, 1.0);
      _zoomed = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Uint8List? bytes = _bytes;
    final Color scrim = AppSurfaces.lightboxScrim;
    final Color glassFill = AppSurfaces.lightboxGlassFill;
    final Color glassBorder = AppSurfaces.lightboxGlassBorder;
    return Material(
      color: const Color(0x00000000),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: motionDuration(context, MemoriaGeometry.modalIn),
        curve: motionCurve(context, smoothOutCurve),
        builder: (BuildContext context, double value, Widget? child) =>
            Opacity(opacity: value, child: child),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: MemoriaGeometry.modalScrimBlur,
                  sigmaY: MemoriaGeometry.modalScrimBlur,
                ),
                child: Container(color: scrim),
              ),
            ),
            Positioned.fill(
              child: Semantics(
                image: bytes != null,
                label: MaterialLocalizations.of(context).closeButtonTooltip,
                button: true,
                child: GestureDetector(
                  key: const Key('image_lightbox'),
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onClose,
                  onDoubleTap: _toggleZoom,
                  child: bytes == null
                      ? Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            size: 48,
                            color: glassBorder,
                          ),
                        )
                      : InteractiveViewer(
                          transformationController: _controller,
                          minScale: 0.8,
                          maxScale: 5,
                          onInteractionEnd: (_) {
                            _zoomed = !_controller.value.isIdentity();
                          },
                          child: Center(
                            child: Image.memory(
                              bytes,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  size: 48,
                                  color: glassBorder,
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 12,
              right: 16,
              child: _GlassCloseButton(
                onTap: widget.onClose,
                label: MaterialLocalizations.of(context).closeButtonTooltip,
                fill: glassFill,
                border: glassBorder,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassCloseButton extends StatelessWidget {
  const _GlassCloseButton({
    required this.onTap,
    required this.label,
    required this.fill,
    required this.border,
  });

  final VoidCallback onTap;
  final String label;
  final Color fill;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: MemoriaGeometry.modalScrimBlur,
          sigmaY: MemoriaGeometry.modalScrimBlur,
        ),
        child: Material(
          color: fill,
          shape: CircleBorder(side: BorderSide(color: border)),
          child: Semantics(
            button: true,
            label: label,
            child: InkWell(
              key: const Key('image_lightbox_close'),
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: const SizedBox(
                width: MemoriaGeometry.modalCloseHit,
                height: MemoriaGeometry.modalCloseHit,
                child: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: Color(0xFFFFFFFF),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
