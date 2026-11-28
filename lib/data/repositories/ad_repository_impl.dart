import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../core/constants/ad_constants.dart';
import '../../domain/entities/ad_native.dart';
import '../../domain/repositories/ad_repository.dart';
import 'admob/ad_consent_controller.dart';
import 'admob/ad_log.dart';
import 'admob/ad_repository_context.dart';
import 'admob/interstitial_ad_controller.dart';
import 'admob/native_ad_controller.dart';
import 'admob/rewarded_ad_controller.dart';

export 'admob/ad_repository_ids.dart' show kMemoriaNativeAdFactory;

/// Gerçek AdMob + UMP uygulaması. Varsayılan olarak üretim ID'leri kullanılır;
/// test ID'leri yalnızca `--dart-define=MEMORIA_AD_TEST=true` ile açılır.
///
/// Bu sınıf yalnızca yaşam döngüsünü orkestrasyon eden ince bir cephedir:
/// onay, interstitial, rewarded ve native akışları kendi denetleyicilerindedir.
class AdMobAdRepository implements AdRepository {
  AdMobAdRepository({
    this.useTestIds = AdConstants.useTestIds,
    this.tagForUnderAgeOfConsent = AdConstants.tagForUnderAgeOfConsent,
    AdRepositoryContext? context,
    Future<void> Function()? sdkInitializer,
    Future<void> Function()? consentRequester,
  }) : _context = context ?? AdRepositoryContext(useTestIds: useTestIds),
       _sdkInitializer = sdkInitializer ?? _initializeGoogleMobileAds,
       // Genel parametre adı korunurken alan özel tutulur.
       // ignore: prefer_initializing_formals
       _consentRequester = consentRequester {
    _consent = AdMobConsentController(
      context: _context,
      onConsentWithdrawal: _clearCachedAdsForConsentWithdrawal,
      onConsentGranted: _startSdkIfAllowed,
      tagForUnderAgeOfConsent: tagForUnderAgeOfConsent,
    );
    _interstitial = AdMobInterstitialController(context: _context);
    _rewarded = AdMobRewardedController(context: _context);
    _native = AdMobNativeController(context: _context);
  }

  final bool useTestIds;
  final bool tagForUnderAgeOfConsent;
  final AdRepositoryContext _context;
  final Future<void> Function() _sdkInitializer;
  final Future<void> Function()? _consentRequester;
  bool _sdkStarted = false;
  Future<void>? _sdkInitFuture;
  late final AdMobConsentController _consent;
  late final AdMobInterstitialController _interstitial;
  late final AdMobRewardedController _rewarded;
  late final AdMobNativeController _native;

  @override
  bool get canRequestAds => _consent.canRequestAds;

  @override
  bool get isInterstitialReady => _interstitial.isReady;

  @override
  bool get isRewardedReady => _rewarded.isReady;

  @override
  Stream<AdNativeEvent> get nativeEvents => _context.nativeEventStream;

  @override
  bool isNativeReady(AdNativePlacement placement) => _native.isReady(placement);

  @override
  DateTime? nativeReadyUntil(AdNativePlacement placement) =>
      _native.readyUntil(placement);

  @override
  Future<void> initialize() async {
    if (_context.initialized) return _context.initCompleter.future;
    _context.initialized = true;
    try {
      await consentBeforeSdk(
        requestConsent: requestConsentUpdate,
        startSdk: _startSdkIfAllowed,
      );
      await loadInterstitial();
      await loadRewarded();
      if (!_context.initCompleter.isCompleted) {
        _context.initCompleter.complete();
      }
    } on Object catch (error, stack) {
      logAdWarning(error, stack);
      if (!_context.initCompleter.isCompleted) {
        _context.initCompleter.complete();
      }
    }
  }

  /// UMP sonucu SDK başlatmasından önce tamamlanır.
  ///
  /// Onay yoksa [startSdk] kendi guard'ı ile hiçbir şey yapmaz; privacy
  /// formuyla sonradan gelen onay aynı yolu yeniden çağırır.
  @visibleForTesting
  static Future<void> consentBeforeSdk({
    required Future<void> Function() requestConsent,
    required Future<void> Function() startSdk,
  }) async {
    await requestConsent();
    await startSdk();
  }

  @override
  Future<void> requestConsentUpdate() {
    final Future<void> Function()? injected = _consentRequester;
    if (injected != null) return injected();
    return _consent.requestConsentUpdate();
  }

  /// Onay varsa SDK'yı tam bir kez başlatır; eşzamanlı çağrılar aynı future'ı bekler.
  Future<void> _startSdkIfAllowed() {
    if (_context.disposed || !_context.canRequestAds) {
      return Future<void>.value();
    }
    if (_sdkStarted) return _sdkInitFuture ?? Future<void>.value();
    _sdkStarted = true;
    final Future<void> initializing = _sdkInitializer().catchError((
      Object error,
      StackTrace stack,
    ) {
      logAdWarning(error, stack);
    });
    _sdkInitFuture = initializing;
    return initializing;
  }

  @visibleForTesting
  Future<void> startSdkIfAllowed() => _startSdkIfAllowed();

  static Future<void> _initializeGoogleMobileAds() async {
    await MobileAds.instance.initialize().timeout(const Duration(seconds: 15));
  }

  @override
  Future<void> loadInterstitial() => _interstitial.load();

  @override
  Future<bool> showInterstitial() => _interstitial.show();

  @override
  Future<void> loadRewarded() => _rewarded.load();

  @override
  Future<bool> showRewarded() => _rewarded.show();

  @override
  Future<void> loadNative({
    required AdNativePlacement placement,
    required String slotId,
    required AdNativeStyle style,
  }) => _native.load(placement: placement, slotId: slotId, style: style);

  @override
  AdNativeView? acquireNativeView(AdNativePlacement placement, String slotId) =>
      _native.acquireView(placement, slotId);

  @override
  void releaseNativeView(AdNativePlacement placement, String slotId) =>
      _native.releaseView(placement, slotId);

  @override
  Future<void> showPrivacyOptionsForm() => _consent.showPrivacyOptionsForm();

  /// Onay geri çekildiğinde önbellekteki hiçbir reklam gösterilmemeli.
  ///
  /// Sıra orijinal uygulamayla aynıdır: retry'ler iptal/edimler sıfırlanır,
  /// interstitial ve rewarded serbest bırakılır, native failed olayları yayınlanır.
  void _clearCachedAdsForConsentWithdrawal() {
    _interstitial.cancelRetryTimers();
    _rewarded.cancelRetryTimers();
    _native.cancelRetryTimers();
    _interstitial.dropCachedAd();
    _rewarded.dropCachedAd();
    _native.clearAdsAndEmitWithdrawal();
  }

  @override
  void dispose() {
    _context.markDisposed();
    // `_isCurrentGeneration` / `_isCurrentConsent` artık `false` döner; ayrıca
    // nesil artışı gerekmez.
    _interstitial.cancelRetryTimers();
    _rewarded.cancelRetryTimers();
    _native.cancelRetryTimers();
    _interstitial.dropCachedAd();
    _rewarded.dropCachedAd();
    _native.disposeAds();
    _context.closeNativeEvents();
  }
}
