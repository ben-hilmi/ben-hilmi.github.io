import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../../core/constants/app_constants.dart';
import '../../../domain/entities/ad_native.dart';
import 'ad_log.dart';
import 'ad_repository_context.dart';
import 'ad_repository_ids.dart';
import 'ad_retry_policy.dart';
import 'google_native_ad_view.dart';

/// Yerleşim bazlı native önbellek, nesil guard'ı ve retry zamanlayıcıları.
class AdMobNativeController {
  AdMobNativeController({required this.context});

  final AdRepositoryContext context;

  final Map<AdNativePlacement, NativeAd> _ads = <AdNativePlacement, NativeAd>{};
  final Map<AdNativePlacement, String> _slotIds = <AdNativePlacement, String>{};
  final Map<AdNativePlacement, DateTime> _readyAt =
      <AdNativePlacement, DateTime>{};
  final Set<AdNativePlacement> _loading = <AdNativePlacement>{};
  final Map<AdNativePlacement, int> _generations = <AdNativePlacement, int>{};
  final Map<AdNativePlacement, int> _retryAttempts = <AdNativePlacement, int>{};
  final Map<AdNativePlacement, Timer> _retryTimers =
      <AdNativePlacement, Timer>{};

  bool isReady(AdNativePlacement placement) =>
      _ads.containsKey(placement) && !_isExpired(placement);

  DateTime? readyUntil(AdNativePlacement placement) {
    final DateTime? ready = _readyAt[placement];
    if (ready == null) return null;
    return ready.add(AppConstants.nativeCacheExpiry);
  }

  bool _isExpired(AdNativePlacement placement) {
    final DateTime? ready = _readyAt[placement];
    return ready == null ||
        DateTime.now().isAfter(ready.add(AppConstants.nativeCacheExpiry));
  }

  Future<void> load({
    required AdNativePlacement placement,
    required String slotId,
    required AdNativeStyle style,
  }) async {
    if (context.disposed) return;
    if (!context.canRequestAds) {
      // Sessiz dönüş UI'yu belirsiz "loading" durumunda bırakır; izin yokluğunu
      // diğer hata yollarıyla aynı olay akışında bildir.
      context.emitNativeEvent(
        AdNativeEvent(
          placement: placement,
          status: AdNativeStatus.failed,
          slotId: slotId,
          error: 'consent required',
        ),
      );
      return;
    }
    if (isReady(placement)) return;
    if (_loading.contains(placement)) return;
    final int generation = (_generations[placement] ?? 0) + 1;
    _generations[placement] = generation;
    bool timedOut = false;
    bool isCurrent() =>
        context.isCurrentGeneration(generation, _generations[placement] ?? -1);
    _loading.add(placement);
    _slotIds[placement] = slotId;
    try {
      final NativeAd ad = NativeAd(
        adUnitId: context.ids.nativeId(placement),
        factoryId: kMemoriaNativeAdFactory,
        listener: NativeAdListener(
          onAdLoaded: (Ad loaded) {
            final NativeAd native = loaded as NativeAd;
            if (!isCurrent() || timedOut || !context.canRequestAds) {
              // Timeout/dispose/onay geri çekilmesinden sonra gelen reklamı
              // önbelleğe koymak yerine hemen serbest bırak.
              native.dispose();
              if (isCurrent()) _loading.remove(placement);
              return;
            }
            _retryAttempts[placement] = 0;
            _retryTimers[placement]?.cancel();
            _retryTimers.remove(placement);
            final NativeAd? old = _ads[placement];
            _ads[placement] = native;
            _readyAt[placement] = DateTime.now();
            _loading.remove(placement);
            if (old != null && old != native) old.dispose();
            context.emitNativeEvent(
              AdNativeEvent(
                placement: placement,
                status: AdNativeStatus.ready,
                slotId: slotId,
                expiresAt: readyUntil(placement),
              ),
            );
          },
          onAdFailedToLoad: (Ad failed, LoadAdError error) {
            failed.dispose();
            if (!isCurrent() || timedOut || !context.canRequestAds) return;
            _loading.remove(placement);
            _ads.remove(placement);
            _readyAt.remove(placement);
            _scheduleRetry(placement: placement, slotId: slotId, style: style);
            context.emitNativeEvent(
              AdNativeEvent(
                placement: placement,
                status: AdNativeStatus.failed,
                slotId: slotId,
                error: error.message,
              ),
            );
          },
          onAdImpression: (Ad ad) {
            if (!isCurrent() || !context.canRequestAds) return;
            context.emitNativeEvent(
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
          if (!isCurrent() || !context.canRequestAds) return;
          _loading.remove(placement);
          _ads.remove(placement);
          _readyAt.remove(placement);
          _scheduleRetry(placement: placement, slotId: slotId, style: style);
          context.emitNativeEvent(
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
      logAdWarning(error, stack);
      if (!isCurrent() || !context.canRequestAds) return;
      _loading.remove(placement);
      _scheduleRetry(placement: placement, slotId: slotId, style: style);
      context.emitNativeEvent(
        AdNativeEvent(
          placement: placement,
          status: AdNativeStatus.failed,
          slotId: slotId,
          error: '$error',
        ),
      );
    }
  }

  void _scheduleRetry({
    required AdNativePlacement placement,
    required String slotId,
    required AdNativeStyle style,
  }) {
    if (context.disposed || !context.canRequestAds || isReady(placement)) {
      return;
    }
    final int attempts = _retryAttempts[placement] ?? 0;
    if (attempts >= AdRetryPolicy.maxAttempts) return;
    final Duration delay = AdRetryPolicy.delay(attempts);
    _retryAttempts[placement] = attempts + 1;
    _retryTimers[placement]?.cancel();
    _retryTimers[placement] = Timer(delay, () {
      if (!context.disposed && context.canRequestAds && !isReady(placement)) {
        unawaited(load(placement: placement, slotId: slotId, style: style));
      }
    });
  }

  AdNativeView? acquireView(AdNativePlacement placement, String slotId) {
    if (context.disposed || !context.canRequestAds) return null;
    final NativeAd? ad = _ads[placement];
    if (ad == null || _isExpired(placement)) return null;
    _slotIds[placement] = slotId;
    return GoogleNativeAdView(ad, slotId);
  }

  void releaseView(AdNativePlacement placement, String slotId) {
    if (_slotIds[placement] != slotId) return;
    _slotIds.remove(placement);
  }

  /// Onay geri çekildiğinde tüm önbelleği serbest bırakır ve eski slot'lar
  /// için `consent withdrawn` olayı yayınlar.
  void clearAdsAndEmitWithdrawal() {
    final Map<AdNativePlacement, String> slots =
        Map<AdNativePlacement, String>.from(_slotIds);
    final Set<AdNativePlacement> placements = <AdNativePlacement>{
      ..._ads.keys,
      ...slots.keys,
    };
    for (final NativeAd ad in _ads.values) {
      ad.dispose();
    }
    _ads.clear();
    _readyAt.clear();
    _loading.clear();
    _slotIds.clear();
    for (final AdNativePlacement placement in placements) {
      context.emitNativeEvent(
        AdNativeEvent(
          placement: placement,
          status: AdNativeStatus.failed,
          slotId: slots[placement],
          error: 'consent withdrawn',
        ),
      );
    }
  }

  /// Dispose sırasında olay yayınlamadan önbelleği serbest bırakır.
  void disposeAds() {
    for (final NativeAd ad in _ads.values) {
      ad.dispose();
    }
    _ads.clear();
    _readyAt.clear();
    _loading.clear();
    _slotIds.clear();
  }

  /// Retry sayaçlarını da sıfırlayarak bekleyen yeniden denemeleri iptal eder.
  void cancelRetryTimers() {
    for (final Timer timer in _retryTimers.values) {
      timer.cancel();
    }
    _retryTimers.clear();
    _retryAttempts.clear();
  }
}
