import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../core/constants/ad_constants.dart';
import '../../core/constants/app_constants.dart';
import '../../core/error/app_logger.dart';
import '../../domain/entities/ad_native.dart';
import '../../domain/repositories/ad_repository.dart';

/// Android native reklam fabrikası kimliği (`MainActivity.kt`).
const String kMemoriaNativeAdFactory = 'memoria_native_ad';

/// Yalnızca hata sınıfını loglar; reklam ID'leri asla yazılmaz.
const String _adTag = 'AdRepository';

class _GoogleNativeAdView implements AdNativeView {
  const _GoogleNativeAdView(this.ad, this.slotId);

  final NativeAd ad;
  final String slotId;

  @override
  Widget build({Key? key, required double width, required double height}) =>
      SizedBox(
        key: key,
        width: width,
        height: height,
        child: AdWidget(ad: ad),
      );

  @override
  void dispose() {
    // Önbellek repository'de tutulur; yuvadan çıkartmak widget'ın işidir.
  }
}

/// Gerçek AdMob + UMP uygulaması. Varsayılan olarak üretim ID'leri kullanılır;
/// test ID'leri yalnızca `--dart-define=MEMORIA_AD_TEST=true` ile açılır.
class AdMobAdRepository implements AdRepository {
  AdMobAdRepository({this.useTestIds = AdConstants.useTestIds});

  final bool useTestIds;
  final Completer<void> _initCompleter = Completer<void>();
  final StreamController<AdNativeEvent> _nativeEvents =
      StreamController<AdNativeEvent>.broadcast();

  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  bool _initialized = false;
  bool _consentChecked = false;
  bool _disposed = false;

  /// Her reklam türü / native yerleşimi kendi neslini kullanır. Timeout veya
  /// dispose sonrası gelen geri çağrılar yalnızca kendi yüklemesini geçersiz
  /// kılar; arka planda çalışan bir native ön yükleme interstitial/rewarded
  /// yüklemesini düşürmez.
  int _interstitialGeneration = 0;
  int _rewardedGeneration = 0;
  final Map<AdNativePlacement, int> _nativeGenerations =
      <AdNativePlacement, int>{};

  static const int _maxRetryAttempts = 3;

  int _interstitialRetryAttempts = 0;
  int _rewardedRetryAttempts = 0;
  final Map<AdNativePlacement, int> _nativeRetryAttempts =
      <AdNativePlacement, int>{};

  Timer? _interstitialRetryTimer;
  Timer? _rewardedRetryTimer;
  final Map<AdNativePlacement, Timer> _nativeRetryTimers =
      <AdNativePlacement, Timer>{};

  bool _interstitialLoading = false;
  bool _rewardedLoading = false;

  static Duration _retryDelay(int attempt) => switch (attempt) {
    0 => const Duration(seconds: 5),
    1 => const Duration(seconds: 15),
    _ => const Duration(seconds: 30),
  };

  void _cancelRetryTimers() {
    _interstitialRetryTimer?.cancel();
    _interstitialRetryTimer = null;
    _rewardedRetryTimer?.cancel();
    _rewardedRetryTimer = null;
    for (final Timer timer in _nativeRetryTimers.values) {
      timer.cancel();
    }
    _nativeRetryTimers.clear();
    _interstitialRetryAttempts = 0;
    _rewardedRetryAttempts = 0;
    _nativeRetryAttempts.clear();
  }

  /// UMP akışları ayrı bir nesil kullanır: form açıkken arka planda çalışan
  /// native ön yükleme kendi neslini ilerletse bile onay geri çağrısı geçerli
  /// kalır.
  int _consentGeneration = 0;

  bool _isCurrentGeneration(int generation, int current) =>
      !_disposed && generation == current;

  bool _isCurrentConsent(int generation) =>
      !_disposed && generation == _consentGeneration;

  final Map<AdNativePlacement, NativeAd> _nativeAds =
      <AdNativePlacement, NativeAd>{};
  final Map<AdNativePlacement, String> _nativeSlotIds =
      <AdNativePlacement, String>{};
  final Map<AdNativePlacement, DateTime> _nativeReadyAt =
      <AdNativePlacement, DateTime>{};
  final Set<AdNativePlacement> _nativeLoading = <AdNativePlacement>{};

  String get _interstitialId =>
      useTestIds ? AdConstants.testInterstitialId : AdConstants.interstitialId;

  String get _rewardedId =>
      useTestIds ? AdConstants.testRewardedId : AdConstants.rewardedId;

  String _nativeId(AdNativePlacement placement) =>
      useTestIds ? AdConstants.testNativeId : AdConstants.unitIdFor(placement);

  @override
  bool get canRequestAds => _consentChecked;

  @override
  bool get isInterstitialReady => _interstitial != null;

  @override
  bool get isRewardedReady => _rewarded != null;

  @override
  Stream<AdNativeEvent> get nativeEvents => _nativeEvents.stream;

  @override
  bool isNativeReady(AdNativePlacement placement) =>
      _nativeAds.containsKey(placement) && !_isNativeExpired(placement);

  @override
  DateTime? nativeReadyUntil(AdNativePlacement placement) {
    final DateTime? readyAt = _nativeReadyAt[placement];
    if (readyAt == null) return null;
    return readyAt.add(AppConstants.nativeCacheExpiry);
  }

  bool _isNativeExpired(AdNativePlacement placement) {
    final DateTime? readyAt = _nativeReadyAt[placement];
    return readyAt == null ||
        DateTime.now().isAfter(readyAt.add(AppConstants.nativeCacheExpiry));
  }

  @override
  Future<void> initialize() async {
    if (_initialized) return _initCompleter.future;
    _initialized = true;
    try {
      await MobileAds.instance.initialize().timeout(
        const Duration(seconds: 15),
      );
      await requestConsentUpdate();
      await loadInterstitial();
      await loadRewarded();
      if (!_initCompleter.isCompleted) _initCompleter.complete();
    } on Object catch (error, stack) {
      AppLogger.warn(_adTag, error, stack);
      if (!_initCompleter.isCompleted) _initCompleter.complete();
    }
  }

  @override
  Future<void> requestConsentUpdate() async {
    if (_disposed) return;
    final int generation = ++_consentGeneration;
    final Completer<void> done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(tagForUnderAgeOfConsent: false),
      () async {
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired((
            FormError? error,
          ) {
            if (error != null) {
              AppLogger.warn(_adTag, StateError('UMP consent form failed'));
            }
          });
          final bool canRequest = await ConsentInformation.instance
              .canRequestAds();
          if (_isCurrentConsent(generation)) {
            _consentChecked = canRequest;
            if (!canRequest) _clearCachedAdsForConsentWithdrawal();
          }
        } on Object catch (error, stack) {
          AppLogger.warn(_adTag, error, stack);
          if (_isCurrentConsent(generation)) _consentChecked = false;
        } finally {
          if (!done.isCompleted) done.complete();
        }
      },
      (FormError error) {
        // UMP başarısızsa reklam isteği atılmaz (PRD §12.1).
        if (_isCurrentConsent(generation)) _consentChecked = false;
        if (!done.isCompleted) done.complete();
      },
    );
    await done.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        if (_isCurrentConsent(generation)) _consentChecked = false;
      },
    );
  }

  /// Onay geri çekildiğinde önbellekteki hiçbir reklam gösterilmemeli.
  void _clearCachedAdsForConsentWithdrawal() {
    _cancelRetryTimers();
    final Map<AdNativePlacement, String> slots =
        Map<AdNativePlacement, String>.from(_nativeSlotIds);
    final Set<AdNativePlacement> placements = <AdNativePlacement>{
      ..._nativeAds.keys,
      ...slots.keys,
    };
    _interstitial?.dispose();
    _rewarded?.dispose();
    _interstitial = null;
    _rewarded = null;
    for (final NativeAd ad in _nativeAds.values) {
      ad.dispose();
    }
    _nativeAds.clear();
    _nativeReadyAt.clear();
    _nativeLoading.clear();
    _nativeSlotIds.clear();
    for (final AdNativePlacement placement in placements) {
      _emit(
        AdNativeEvent(
          placement: placement,
          status: AdNativeStatus.failed,
          slotId: slots[placement],
          error: 'consent withdrawn',
        ),
      );
    }
  }

  @override
  Future<void> loadInterstitial() async {
    if (_disposed || !canRequestAds || _interstitial != null || _interstitialLoading) return;
    _interstitialLoading = true;
    _interstitialRetryTimer?.cancel();
    final int generation = ++_interstitialGeneration;
    bool timedOut = false;
    bool isCurrent() =>
        _isCurrentGeneration(generation, _interstitialGeneration);
    try {
      await InterstitialAd.load(
        adUnitId: _interstitialId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (InterstitialAd ad) {
            _interstitialLoading = false;
            if (!isCurrent() || timedOut || !canRequestAds) {
              ad.dispose();
              return;
            }
            _interstitialRetryAttempts = 0;
            final InterstitialAd? old = _interstitial;
            _interstitial = ad;
            if (old != null && old != ad) old.dispose();
          },
          onAdFailedToLoad: (LoadAdError error) {
            _interstitialLoading = false;
            if (isCurrent() && !timedOut) {
              _interstitial = null;
              _scheduleInterstitialRetry();
            }
          },
        ),
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          timedOut = true;
          _interstitialLoading = false;
          if (isCurrent()) {
            _interstitial = null;
            _scheduleInterstitialRetry();
          }
        },
      );
    } on Object catch (error, stack) {
      _interstitialLoading = false;
      AppLogger.warn(_adTag, error, stack);
      if (isCurrent()) {
        _interstitial = null;
        _scheduleInterstitialRetry();
      }
    }
  }

  void _scheduleInterstitialRetry() {
    if (_disposed || !canRequestAds || _interstitial != null) return;
    if (_interstitialRetryAttempts >= _maxRetryAttempts) return;
    final Duration delay = _retryDelay(_interstitialRetryAttempts++);
    _interstitialRetryTimer?.cancel();
    _interstitialRetryTimer = Timer(delay, () {
      if (!_disposed && canRequestAds && _interstitial == null && !_interstitialLoading) {
        unawaited(loadInterstitial());
      }
    });
  }

  @override
  Future<bool> showInterstitial() async {
    // Onay geri çekilmişse önbellekteki reklamı asla gösterme.
    if (_disposed || !canRequestAds) return false;
    final InterstitialAd? ad = _interstitial;
    if (ad == null) {
      unawaited(loadInterstitial());
      return false;
    }
    _interstitial = null;
    final Completer<bool> shown = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdFailedToShowFullScreenContent: (InterstitialAd ad, AdError error) {
        ad.dispose();
        if (!shown.isCompleted) shown.complete(false);
      },
      onAdDismissedFullScreenContent: (InterstitialAd ad) {
        ad.dispose();
        if (!shown.isCompleted) shown.complete(true);
      },
    );
    try {
      await ad.show();
    } on Object catch (error, stack) {
      AppLogger.warn(_adTag, error, stack);
      if (!shown.isCompleted) shown.complete(false);
    }
    unawaited(loadInterstitial());
    return shown.future.timeout(
      const Duration(minutes: 2),
      onTimeout: () => false,
    );
  }

  @override
  Future<void> loadRewarded() async {
    if (_disposed || !canRequestAds || _rewarded != null || _rewardedLoading) return;
    _rewardedLoading = true;
    _rewardedRetryTimer?.cancel();
    final int generation = ++_rewardedGeneration;
    bool timedOut = false;
    bool isCurrent() => _isCurrentGeneration(generation, _rewardedGeneration);
    try {
      await RewardedAd.load(
        adUnitId: _rewardedId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (RewardedAd ad) {
            _rewardedLoading = false;
            if (!isCurrent() || timedOut || !canRequestAds) {
              ad.dispose();
              return;
            }
            _rewardedRetryAttempts = 0;
            final RewardedAd? old = _rewarded;
            _rewarded = ad;
            if (old != null && old != ad) old.dispose();
          },
          onAdFailedToLoad: (LoadAdError error) {
            _rewardedLoading = false;
            if (isCurrent() && !timedOut) {
              _rewarded = null;
              _scheduleRewardedRetry();
            }
          },
        ),
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          timedOut = true;
          _rewardedLoading = false;
          if (isCurrent()) {
            _rewarded = null;
            _scheduleRewardedRetry();
          }
        },
      );
    } on Object catch (error, stack) {
      _rewardedLoading = false;
      AppLogger.warn(_adTag, error, stack);
      if (isCurrent()) {
        _rewarded = null;
        _scheduleRewardedRetry();
      }
    }
  }

  void _scheduleRewardedRetry() {
    if (_disposed || !canRequestAds || _rewarded != null) return;
    if (_rewardedRetryAttempts >= _maxRetryAttempts) return;
    final Duration delay = _retryDelay(_rewardedRetryAttempts++);
    _rewardedRetryTimer?.cancel();
    _rewardedRetryTimer = Timer(delay, () {
      if (!_disposed && canRequestAds && _rewarded == null && !_rewardedLoading) {
        unawaited(loadRewarded());
      }
    });
  }

  @override
  Future<bool> showRewarded() async {
    if (_disposed || !canRequestAds) return false;
    final RewardedAd? ad = _rewarded;
    if (ad == null) {
      await loadRewarded();
      final RewardedAd? retried = _rewarded;
      if (retried == null || _disposed || !canRequestAds) return false;
      return _showRewardedAd(retried);
    }
    return _showRewardedAd(ad);
  }

  Future<bool> _showRewardedAd(RewardedAd ad) async {
    _rewarded = null;
    final Completer<bool> rewarded = Completer<bool>();
    void onEarned(AdWithoutView ad, RewardItem reward) {
      if (!rewarded.isCompleted) rewarded.complete(true);
    }

    ad.onUserEarnedRewardCallback = onEarned;
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdFailedToShowFullScreenContent: (RewardedAd ad, AdError error) {
        ad.dispose();
        if (!rewarded.isCompleted) rewarded.complete(false);
      },
      onAdDismissedFullScreenContent: (RewardedAd ad) {
        ad.dispose();
        if (!rewarded.isCompleted) rewarded.complete(false);
      },
    );
    try {
      await ad.show(onUserEarnedReward: onEarned);
    } on Object catch (error, stack) {
      AppLogger.warn(_adTag, error, stack);
      if (!rewarded.isCompleted) rewarded.complete(false);
    }
    unawaited(loadRewarded());
    return rewarded.future.timeout(
      const Duration(minutes: 5),
      onTimeout: () => false,
    );
  }

  @override
  Future<void> loadNative({
    required AdNativePlacement placement,
    required String slotId,
    required AdNativeStyle style,
  }) async {
    if (_disposed || !canRequestAds || isNativeReady(placement)) return;
    if (_nativeLoading.contains(placement)) return;
    final int generation = (_nativeGenerations[placement] ?? 0) + 1;
    _nativeGenerations[placement] = generation;
    bool timedOut = false;
    bool isCurrent() =>
        _isCurrentGeneration(generation, _nativeGenerations[placement] ?? -1);
    _nativeLoading.add(placement);
    _nativeSlotIds[placement] = slotId;
    try {
      final NativeAd ad = NativeAd(
        adUnitId: _nativeId(placement),
        factoryId: kMemoriaNativeAdFactory,
        listener: NativeAdListener(
          onAdLoaded: (Ad loaded) {
            final NativeAd native = loaded as NativeAd;
            if (!isCurrent() || timedOut || !canRequestAds) {
              // Timeout/dispose/onay geri çekilmesinden sonra gelen reklamı
              // önbelleğe koymak yerine hemen serbest bırak.
              native.dispose();
              if (isCurrent()) _nativeLoading.remove(placement);
              return;
            }
            _nativeRetryAttempts[placement] = 0;
            _nativeRetryTimers[placement]?.cancel();
            _nativeRetryTimers.remove(placement);
            final NativeAd? old = _nativeAds[placement];
            _nativeAds[placement] = native;
            _nativeReadyAt[placement] = DateTime.now();
            _nativeLoading.remove(placement);
            if (old != null && old != native) old.dispose();
            _emit(
              AdNativeEvent(
                placement: placement,
                status: AdNativeStatus.ready,
                slotId: slotId,
                expiresAt: nativeReadyUntil(placement),
              ),
            );
          },
          onAdFailedToLoad: (Ad failed, LoadAdError error) {
            failed.dispose();
            if (!isCurrent() || timedOut || !canRequestAds) return;
            _nativeLoading.remove(placement);
            _nativeAds.remove(placement);
            _nativeReadyAt.remove(placement);
            _scheduleNativeRetry(
              placement: placement,
              slotId: slotId,
              style: style,
            );
            _emit(
              AdNativeEvent(
                placement: placement,
                status: AdNativeStatus.failed,
                slotId: slotId,
                error: error.message,
              ),
            );
          },
          onAdImpression: (Ad ad) {
            if (!isCurrent() || !canRequestAds) return;
            _emit(
              AdNativeEvent(
                placement: placement,
                status: AdNativeStatus.ready,
                slotId: slotId,
                gesture: AdNativeGesture.presented,
              ),
            );
          },
        ),
        request: const AdRequest(),
        customOptions: style.toMap(),
      );
      await ad.load().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          timedOut = true;
          if (!isCurrent() || !canRequestAds) return;
          _nativeLoading.remove(placement);
          _nativeAds.remove(placement);
          _nativeReadyAt.remove(placement);
          _scheduleNativeRetry(
            placement: placement,
            slotId: slotId,
            style: style,
          );
          _emit(
            AdNativeEvent(
              placement: placement,
              status: AdNativeStatus.failed,
              slotId: slotId,
              error: 'load timeout',
            ),
          );
        },
      );
    } on Object catch (error, stack) {
      AppLogger.warn(_adTag, error, stack);
      if (!isCurrent() || !canRequestAds) return;
      _nativeLoading.remove(placement);
      _scheduleNativeRetry(
        placement: placement,
        slotId: slotId,
        style: style,
      );
      _emit(
        AdNativeEvent(
          placement: placement,
          status: AdNativeStatus.failed,
          slotId: slotId,
          error: '$error',
        ),
      );
    }
  }

  void _scheduleNativeRetry({
    required AdNativePlacement placement,
    required String slotId,
    required AdNativeStyle style,
  }) {
    if (_disposed || !canRequestAds || isNativeReady(placement)) return;
    final int attempts = _nativeRetryAttempts[placement] ?? 0;
    if (attempts >= _maxRetryAttempts) return;
    final Duration delay = _retryDelay(attempts);
    _nativeRetryAttempts[placement] = attempts + 1;
    _nativeRetryTimers[placement]?.cancel();
    _nativeRetryTimers[placement] = Timer(delay, () {
      if (!_disposed && canRequestAds && !isNativeReady(placement)) {
        unawaited(
          loadNative(
            placement: placement,
            slotId: slotId,
            style: style,
          ),
        );
      }
    });
  }

  void _emit(AdNativeEvent event) {
    if (!_nativeEvents.isClosed) _nativeEvents.add(event);
  }

  @override
  AdNativeView? acquireNativeView(AdNativePlacement placement, String slotId) {
    if (_disposed || !canRequestAds) return null;
    final NativeAd? ad = _nativeAds[placement];
    if (ad == null || _isNativeExpired(placement)) return null;
    _nativeSlotIds[placement] = slotId;
    return _GoogleNativeAdView(ad, slotId);
  }

  @override
  void releaseNativeView(AdNativePlacement placement, String slotId) {
    if (_nativeSlotIds[placement] != slotId) return;
    _nativeSlotIds.remove(placement);
  }

  @override
  Future<void> showPrivacyOptionsForm() async {
    if (_disposed) return;
    final int generation = ++_consentGeneration;
    final Completer<void> checked = Completer<void>();
    try {
      await ConsentForm.showPrivacyOptionsForm((FormError? error) {
        if (error != null) {
          AppLogger.warn(_adTag, StateError('UMP privacy form failed'));
        }
        // Form kapandıktan sonra SDK iznini yeniden oku: kullanıcı onayı
        // geri çekmiş olabilir. Callback dispose sonrası gelirse yoksay.
        unawaited(() async {
          final bool canRequest = await ConsentInformation.instance
              .canRequestAds();
          if (_isCurrentConsent(generation)) {
            _consentChecked = canRequest;
            if (!canRequest) _clearCachedAdsForConsentWithdrawal();
          }
          if (!checked.isCompleted) checked.complete();
        }());
      });
      await checked.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () {},
      );
    } on Object catch (error, stack) {
      // Form açılamazsa UI bilgi mesajı gösterir (Vite aynı davranışı uygular).
      AppLogger.warn(_adTag, error, stack);
      if (!checked.isCompleted) checked.complete();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelRetryTimers();
    // _isCurrentGeneration / _isCurrentConsent artık `false` döner; ayrıca
    // nesil artışı gerekmez.
    _interstitial?.dispose();
    _rewarded?.dispose();
    _interstitial = null;
    _rewarded = null;
    for (final NativeAd ad in _nativeAds.values) {
      ad.dispose();
    }
    _nativeAds.clear();
    _nativeReadyAt.clear();
    _nativeLoading.clear();
    _nativeSlotIds.clear();
    if (!_nativeEvents.isClosed) _nativeEvents.close();
  }
}

/// Testler ve cihazsız akışlar için reklam repository'si.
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
