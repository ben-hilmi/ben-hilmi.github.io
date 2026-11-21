/// Vite `App.jsx` + `utils/appInteractionPolicy.js` kararlarının tek Dart
/// kaynağı. UI yalnızca anlık durumu [InteractionSnapshot] olarak verir;
/// kararlar burada saf fonksiyonlarla alınır ve `fakeAsync`/unit test ile
/// doğrulanabilir.
///
/// Kritik ayrım:
/// - tam kart reklamını yalnızca nudge, kilit ve açık modal engeller;
/// - değerlendirme isteğini ayrıca besteci odağı/metin/görsel/düzenleme engeller.
///
/// Besteci odağını reklam engeline katmak, açılışta otomatik odak yüzünden
/// yerel reklamın hiç ön yüklenmemesine yol açmıştı. Bu ayrım artık tip ve test
/// ile korunuyor.
class InteractionSnapshot {
  const InteractionSnapshot({
    required this.nudging,
    required this.locked,
    required this.navigatorCanPop,
    required this.composerFocused,
    required this.pickingImage,
    required this.pendingImage,
    required this.editingEntry,
    required this.composerHasText,
    this.submitting = false,
  });

  final bool nudging;
  final bool locked;
  final bool navigatorCanPop;
  final bool composerFocused;
  final bool pickingImage;
  final bool pendingImage;
  final bool editingEntry;
  final bool composerHasText;
  final bool submitting;
}

abstract final class InteractionPolicy {
  /// `useFullCardAdFlow` / `useHomeNativeAd` gösterim engeli.
  ///
  /// Ön yükleme bu bayrağa bakmaz; yalnızca gösterim ve gezinme yakalama bakar.
  static bool adBlocked(InteractionSnapshot state) =>
      state.nudging ||
      state.locked ||
      state.navigatorCanPop ||
      state.submitting ||
      state.pickingImage;

  /// `isReviewPromptBlocked` + açık modal/kilit kontrolü.
  static bool reviewBlocked(InteractionSnapshot state) =>
      adBlocked(state) ||
      state.composerFocused ||
      state.pickingImage ||
      state.pendingImage ||
      state.editingEntry ||
      state.composerHasText;
}
