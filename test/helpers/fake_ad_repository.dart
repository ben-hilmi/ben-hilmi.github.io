import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/domain/entities/ad_native.dart';
import 'package:memoria_flutter/domain/repositories/ad_repository.dart';

/// Testler ve cihazsız akışlar için reklam repository'si.
///
/// Üretim kütüphanesinde (`lib/`) tutulmaz: gerçek uygulama `AdRepositoryImpl`
/// kullanır. Testler bu sahteyi `test/helpers/` üzerinden içe aktarır.
class FakeAdRepository implements AdRepository {
  FakeAdRepository({
    this.consent = true,
    this.interstitialReady = true,
    this.rewardedReady = true,
    this.interstitialSucceeds = true,
    this.rewardedSucceeds = true,
    this.nativeReady = false,
    this._nativeAutoReady = true,
  });

  bool consent;
  bool interstitialReady;
  bool rewardedReady;
  bool interstitialSucceeds;
  bool rewardedSucceeds;
  bool nativeReady;
  final bool _nativeAutoReady;

  int interstitialLoads = 0;
  int interstitialShows = 0;
  int rewardedLoads = 0;
  int rewardedShows = 0;
  int nativeLoads = 0;

  final StreamController<AdNativeEvent> _nativeEvents =
      StreamController<AdNativeEvent>.broadcast();

  @override
  Stream<AdNativeEvent> get nativeEvents => _nativeEvents.stream;

  @override
  bool get canRequestAds => consent;

  @override
  bool get isInterstitialReady => interstitialReady;

  @override
  bool get isRewardedReady => rewardedReady;

  @override
  bool isNativeReady(AdNativePlacement placement) => nativeReady;

  @override
  DateTime? nativeReadyUntil(AdNativePlacement placement) =>
      nativeReady ? DateTime.now().add(AppConstants.nativeCacheExpiry) : null;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> requestConsentUpdate() async {}

  @override
  Future<void> loadInterstitial() async {
    interstitialLoads++;
    interstitialReady = true;
  }

  @override
  Future<bool> showInterstitial() async {
    if (!consent || !interstitialReady) return false;
    interstitialReady = false;
    interstitialShows++;
    return interstitialSucceeds;
  }

  @override
  Future<void> loadRewarded() async {
    rewardedLoads++;
    rewardedReady = true;
  }

  @override
  Future<bool> showRewarded() async {
    if (!consent || !rewardedReady) return false;
    rewardedReady = false;
    rewardedShows++;
    return rewardedSucceeds;
  }

  @override
  Future<void> loadNative({
    required AdNativePlacement placement,
    required String slotId,
    required AdNativeStyle style,
  }) async {
    nativeLoads++;
    if (_nativeAutoReady && consent) {
      nativeReady = true;
      _nativeEvents.add(
        AdNativeEvent(
          placement: placement,
          status: AdNativeStatus.ready,
          slotId: slotId,
          expiresAt: nativeReadyUntil(placement),
        ),
      );
    }
  }

  @override
  AdNativeView? acquireNativeView(AdNativePlacement placement, String slotId) =>
      nativeReady ? _FakeNativeAdView(slotId) : null;

  @override
  void releaseNativeView(AdNativePlacement placement, String slotId) {}

  void emitPresentation(AdNativePlacement placement, String slotId) {
    _nativeEvents.add(
      AdNativeEvent(
        placement: placement,
        status: AdNativeStatus.ready,
        slotId: slotId,
        gesture: AdNativeGesture.presented,
      ),
    );
  }

  @override
  Future<void> showPrivacyOptionsForm() async {}

  @override
  void dispose() {
    _nativeEvents.close();
  }
}

class _FakeNativeAdView implements AdNativeView {
  const _FakeNativeAdView(this.slotId);

  final String slotId;

  @override
  Widget build({Key? key, required double width, required double height}) =>
      SizedBox(key: key, width: width, height: height);

  @override
  void dispose() {}
}
