import 'dart:async';

import '../../../domain/entities/ad_native.dart';
import 'ad_repository_ids.dart';

/// Reklam denetleyicilerinin paylaştığı tek durum kabı.
///
/// Nesiller, onay bayrağı, init completer ve native olay akışı burada tutulur;
/// denetleyiciler yalnızca kendi reklam türünün önbelleğini yönetir.
class AdRepositoryContext {
  AdRepositoryContext({required this.useTestIds})
    : ids = AdMobAdIds(useTestIds: useTestIds);

  final bool useTestIds;
  final AdMobAdIds ids;
  final Completer<void> initCompleter = Completer<void>();
  final StreamController<AdNativeEvent> nativeEvents =
      StreamController<AdNativeEvent>.broadcast();

  bool initialized = false;
  bool consentChecked = false;
  bool disposed = false;
  int consentGeneration = 0;

  Stream<AdNativeEvent> get nativeEventStream => nativeEvents.stream;

  /// Orijinal `canRequestAds` getter'ı gibi `disposed` durumunu içermez;
  /// yaşam döngüsü kontrolleri çağıran tarafta ayrıca yapılır.
  bool get canRequestAds => consentChecked;

  bool isCurrentGeneration(int generation, int current) =>
      !disposed && generation == current;

  bool isCurrentConsent(int generation) =>
      !disposed && generation == consentGeneration;

  void emitNativeEvent(AdNativeEvent event) {
    if (!nativeEvents.isClosed) nativeEvents.add(event);
  }

  void closeNativeEvents() {
    if (!nativeEvents.isClosed) nativeEvents.close();
  }

  void markDisposed() => disposed = true;
}
