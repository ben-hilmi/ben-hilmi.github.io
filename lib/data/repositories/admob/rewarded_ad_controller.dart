import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_log.dart';
import 'ad_repository_context.dart';
import 'ad_retry_policy.dart';
import 'rewarded_ad_completion.dart';

/// Rewarded yükleme/gösterme, nesil guard'ı ve retry zamanlayıcısı.
class AdMobRewardedController {
  AdMobRewardedController({required this.context});

  final AdRepositoryContext context;

  RewardedAd? _ad;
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
      await RewardedAd.load(
        adUnitId: context.ids.rewardedId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (RewardedAd ad) {
            _loading = false;
            if (!isCurrent() || timedOut || !context.canRequestAds) {
              ad.dispose();
              return;
            }
            _retryAttempts = 0;
            final RewardedAd? old = _ad;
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
    if (context.disposed || !context.canRequestAds) return false;
    final RewardedAd? ad = _ad;
    if (ad == null) {
      await load();
      final RewardedAd? retried = _ad;
      if (retried == null || context.disposed || !context.canRequestAds) {
        return false;
      }
      return _showAd(retried);
    }
    return _showAd(ad);
  }

  Future<bool> _showAd(RewardedAd ad) async {
    _ad = null;
    final RewardedAdCompletion completion = RewardedAdCompletion();
    bool adDisposed = false;
    void disposeAd() {
      if (adDisposed) return;
      adDisposed = true;
      ad.dispose();
    }

    void onEarned(AdWithoutView earnedAd, RewardItem reward) =>
        completion.earned();

    ad.onUserEarnedRewardCallback = onEarned;
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdFailedToShowFullScreenContent: (RewardedAd failed, AdError error) {
        completion.failed();
        disposeAd();
      },
      onAdDismissedFullScreenContent: (RewardedAd dismissed) {
        // Ödül bu callback'den sonra da gelebilir: sonucu ve dispose işlemini
        // tolerans penceresine erteleriz, geç ödül kazanır.
        completion.dismissed();
        unawaited(
          completion.future.then((_) {
            disposeAd();
          }),
        );
      },
    );
    try {
      await ad.show(onUserEarnedReward: onEarned);
    } on Object catch (error, stack) {
      logAdWarning(error, stack);
      completion.failed();
      disposeAd();
    }
    unawaited(load());
    try {
      return await completion.future.timeout(
        const Duration(minutes: 5),
        onTimeout: () => false,
      );
    } finally {
      completion.dispose();
    }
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
