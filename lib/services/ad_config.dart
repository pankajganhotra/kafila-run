import 'package:flutter/foundation.dart';

/// Every AdMob ID lives here. Debug/profile builds use Google's test units so
/// we never serve (or click) live ads in dev; release builds use the real IDs.
class AdConfig {
  AdConfig._();

  /// Must match com.google.android.gms.ads.APPLICATION_ID in AndroidManifest.xml.
  static const appId = 'ca-app-pub-1175295599866632~1615286102';
  static const _live = !kDebugMode && !kProfileMode;
  static const bannerUnitId = _live
      ? 'ca-app-pub-1175295599866632/2297812381'
      : 'ca-app-pub-3940256099942544/9214589741';
  static const interstitialUnitId = _live
      ? 'ca-app-pub-1175295599866632/8381196972'
      : 'ca-app-pub-3940256099942544/1033173712';
  static const rewardedUnitId = _live
      ? 'ca-app-pub-1175295599866632/2465333347'
      : 'ca-app-pub-3940256099942544/5224354917';
}
