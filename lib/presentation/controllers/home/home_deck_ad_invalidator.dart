import 'dart:ui' show VoidCallback;

/// `setState` sonrası reklam engelinin kare başına en fazla bir kez
/// yeniden hesaplanmasını sağlar.
///
/// Widget'a bağımlı değildir; `addPostFrameCallback`, `isActive` ve `flush`
/// callback'leri `HomeDeck` tarafından enjekte edilir.
class AdBlockedInvalidator {
  AdBlockedInvalidator({
    required this.addPostFrameCallback,
    required this.isActive,
    required this.flush,
  });

  final void Function(VoidCallback callback) addPostFrameCallback;
  final bool Function() isActive;
  final VoidCallback flush;

  bool _dirty = false;
  bool _scheduled = false;
  bool _disposed = false;

  void markDirty() {
    if (_disposed || _dirty) return;
    _dirty = true;
    if (_scheduled) return;
    _scheduled = true;
    addPostFrameCallback(_onFrame);
  }

  void _onFrame() {
    _scheduled = false;
    if (_disposed || !isActive()) return;
    if (!_dirty) return;
    _dirty = false;
    flush();
  }

  void dispose() {
    _disposed = true;
    _dirty = false;
    _scheduled = false;
  }
}
