import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// Vite `StorageErrorNotice.jsx` karşılığı.
///
/// Alt ortada `bottom: 90`, `min(340px, 90vw)`, `radius 16`, hata metni ve
/// "Tekrar dene" düğmesi. `partial`/`keyUnavailable` durumlarına göre metin
/// değişir.
class StorageErrorNotice extends StatelessWidget {
  const StorageErrorNotice({
    super.key,
    required this.backgroundColor,
    required this.textColor,
    required this.buttonColor,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final Color backgroundColor;
  final Color textColor;
  final Color buttonColor;
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width * 0.9 < 340
        ? MediaQuery.sizeOf(context).width * 0.9
        : 340;
    return Positioned(
      left: 0,
      right: 0,
      bottom: MediaQuery.paddingOf(context).bottom + 92,
      child: Center(
        child: Container(
          key: const Key('storage_error_notice'),
          width: width,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                message,
                style: TextStyle(color: textColor, fontSize: 13, height: 1.45),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const Key('storage_error_retry'),
                  onPressed: onRetry,
                  child: Text(
                    retryLabel,
                    style: TextStyle(color: buttonColor, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vite `setLightboxImg(entry.image)` akışı: verilen data URL'i tam ekran
/// lightbox olarak en üst overlay katmanına yerleştirir.
void showImageLightbox(BuildContext context, String data) {
  final OverlayState overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (BuildContext _) => ImageLightbox(
      data: data,
      onClose: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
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
      _controller.value = Matrix4.identity()..scale(2.5);
      _zoomed = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Uint8List? bytes = _decode(widget.data);
    return Material(
      color: Colors.transparent,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
              child: Container(color: const Color(0xFC010104)),
            ),
          ),
          Positioned.fill(
            child: GestureDetector(
              key: const Key('image_lightbox'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onClose,
              onDoubleTap: _toggleZoom,
              child: bytes == null
                  ? const Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 48,
                        color: Colors.white54,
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
                          errorBuilder: (_, __, ___) => const Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              size: 48,
                              color: Colors.white54,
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
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassCloseButton extends StatelessWidget {
  const _GlassCloseButton({required this.onTap, required this.label});

  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: const Color(0x33FFFFFF),
          shape: const CircleBorder(
            side: BorderSide(color: Color(0x4DFFFFFF)),
          ),
          child: InkWell(
            key: const Key('image_lightbox_close'),
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: const SizedBox(
              width: 36,
              height: 36,
              child: Icon(Icons.close_rounded, size: 20, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
