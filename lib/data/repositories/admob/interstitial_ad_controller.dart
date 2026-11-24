import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_log.dart';
import 'ad_repository_context.dart';
import 'ad_retry_policy.dart';

/// Interstitial yükleme/gösterme, nesil guard'ı ve retry zamanlayıcısı.
class AdMobInterstitialController {
  AdMobInterstitialController({required this.context});

  final AdRepositoryContext context;

  InterstitialAd? _ad;
  int _generation = 0;
  int _retryAttempts = 0;
  Timer? _retryTimer;
  bool _loading = false;

  bool get isReady => _ad != null;

  Future<void> load() async {
    if (context.disposed || !context.canRequestAds || _ad != null || _loading) {
      return;
    }
    _loading = true;
    _retryTimer?.cancel();
    final int generation = ++_generation;
    bool timedOut = false;
    bool isCurrent() => context.isCurrentGeneration(generation, _generation);
    try {
      await InterstitialAd.load(
        adUnitId: context.ids.interstitialId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (InterstitialAd ad) {
            _loading = false;
            if (!isCurrent() || timedOut || !context.canRequestAds) {
              ad.dispose();
              return;
            }
            _retryAttempts = 0;
            final InterstitialAd? old = _ad;
            _ad = ad;
            if (old != null && old != ad) old.dispose();
          },
          onAdFailedToLoad: (LoadAdError error) {
            _loading = false;
            if (isCurrent() && !timedOut) {
              _ad = null;
              _scheduleRetry();
            }
          },
        ),
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          timedOut = true;
          _loading = false;
          if (isCurrent()) {
            _ad = null;
            _scheduleRetry();
          }
        },
      );
    } on Object catch (error, stack) {
      _loading = false;
      logAdWarning(error, stack);
      if (isCurrent()) {
        _ad = null;
        _scheduleRetry();
      }
    }
  }

  void _scheduleRetry() {
    if (context.disposed || !context.canRequestAds || _ad != null) return;
    if (_retryAttempts >= AdRetryPolicy.maxAttempts) return;
    final Duration delay = AdRetryPolicy.delay(_retryAttempts++);
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      if (!context.disposed &&
          context.canRequestAds &&
          _ad == null &&
          !_loading) {
        unawaited(load());
      }
    });
  }

  Future<bool> show() async {
    // Onay geri çekilmişse önbellekteki reklamı asla gösterme.
    if (context.disposed || !context.canRequestAds) return false;
    final InterstitialAd? ad = _ad;
    if (ad == null) {
      unawaited(load());
      return false;
    }
    _ad = null;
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
      logAdWarning(error, stack);
      if (!shown.isCompleted) shown.complete(false);
    }
    unawaited(load());
    return shown.future.timeout(
      const Duration(minutes: 2),
      onTimeout: () => false,
    );
  }

  /// Onay geri çekildiğinde veya dispose sırasında önbelleği serbest bırakır.
  void dropCachedAd() {
    _ad?.dispose();
    _ad = null;
  }

  /// Retry sayacını da sıfırlayarak bekleyen yeniden denemeleri iptal eder.
  void cancelRetryTimers() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _retryAttempts = 0;
  }
}
