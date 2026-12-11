import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_config.dart';

/// Thin wrapper over AdMob + UMP consent. Every call swallows failure so the
/// game stays fully playable offline or with ads blocked. Swap [Ads.instance]
/// in tests (it defaults to a no-op; main() installs the real one).
abstract class Ads {
  static Ads instance = NoopAds();

  /// Runs UMP consent (EU/UK), then initializes the SDK and preloads ads.
  Future<void> init();

  bool get rewardedReady;

  /// Shows the rewarded ad. Resolves true only if the reward was earned.
  Future<bool> showRewarded();

  /// Shows an interstitial if one is loaded; resolves when it is dismissed
  /// (immediately if none is available).
  Future<void> showInterstitial();

  /// Moment the last full-screen ad (rewarded or interstitial) was shown.
  DateTime? get lastFullScreenAd;

  /// Adaptive banner for the main menu, or null if ads are unavailable.
  Future<BannerAd?> loadBanner(int widthDp);
}

class NoopAds extends Ads {
  @override
  Future<void> init() async {}
  @override
  bool get rewardedReady => false;
  @override
  Future<bool> showRewarded() async => false;
  @override
  Future<void> showInterstitial() async {}
  @override
  DateTime? get lastFullScreenAd => null;
  @override
  Future<BannerAd?> loadBanner(int widthDp) async => null;
}

class AdMobAds extends Ads {
  RewardedAd? _rewarded;
  InterstitialAd? _interstitial;
  bool _canRequest = false;
  DateTime? _last;
  final Completer<void> _ready = Completer<void>();

  @override
  DateTime? get lastFullScreenAd => _last;

  @override
  bool get rewardedReady => _rewarded != null;

  @override
  Future<void> init() async {
    try {
      await _consent();
      // Also covers returning users whose consent was gathered earlier.
      _canRequest = await ConsentInformation.instance.canRequestAds();
      if (!_canRequest) return;
      await MobileAds.instance.updateRequestConfiguration(RequestConfiguration(
        tagForChildDirectedTreatment: TagForChildDirectedTreatment.no,
      ));
      await MobileAds.instance.initialize();
      _loadRewarded();
      _loadInterstitial();
    } catch (e) {
      debugPrint('Ads init failed: $e');
    } finally {
      if (!_ready.isCompleted) _ready.complete();
    }
  }

  Future<void> _consent() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(
        consentDebugSettings: null,
        tagForUnderAgeOfConsent: false,
      ),
      () async {
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired((_) {});
        } catch (e) {
          debugPrint('UMP form failed: $e');
        }
        if (!done.isCompleted) done.complete();
      },
      (error) {
        debugPrint('UMP update failed: ${error.message}');
        if (!done.isCompleted) done.complete();
      },
    );
    return done.future.timeout(const Duration(seconds: 20), onTimeout: () {});
  }

  void _loadRewarded() {
    RewardedAd.load(
      adUnitId: AdConfig.rewardedUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewarded = ad,
        onAdFailedToLoad: (e) => _rewarded = null,
      ),
    );
  }

  void _loadInterstitial() {
    InterstitialAd.load(
      adUnitId: AdConfig.interstitialUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (e) => _interstitial = null,
      ),
    );
  }

  @override
  Future<bool> showRewarded() async {
    final ad = _rewarded;
    if (ad == null) return false;
    _rewarded = null;
    final result = Completer<bool>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _loadRewarded();
        if (!result.isCompleted) result.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (a, e) {
        a.dispose();
        _loadRewarded();
        if (!result.isCompleted) result.complete(false);
      },
    );
    _last = DateTime.now();
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    return result.future;
  }

  @override
  Future<void> showInterstitial() async {
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    final done = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _loadInterstitial();
        if (!done.isCompleted) done.complete();
      },
      onAdFailedToShowFullScreenContent: (a, e) {
        a.dispose();
        _loadInterstitial();
        if (!done.isCompleted) done.complete();
      },
    );
    _last = DateTime.now();
    await ad.show();
    return done.future;
  }

  @override
  Future<BannerAd?> loadBanner(int widthDp) async {
    await _ready.future; // the menu shows before consent/init finishes
    if (!_canRequest) return null;
    try {
      final size =
          await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(widthDp);
      if (size == null) return null;
      final loaded = Completer<BannerAd?>();
      final banner = BannerAd(
        adUnitId: AdConfig.bannerUnitId,
        size: size,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (a) {
            if (!loaded.isCompleted) loaded.complete(a as BannerAd);
          },
          onAdFailedToLoad: (a, e) {
            a.dispose();
            if (!loaded.isCompleted) loaded.complete(null);
          },
        ),
      );
      await banner.load();
      return await loaded.future.timeout(const Duration(seconds: 15), onTimeout: () {
        banner.dispose();
        return null;
      });
    } catch (e) {
      debugPrint('Banner failed: $e');
      return null;
    }
  }
}
