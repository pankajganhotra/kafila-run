/// Every AdMob ID lives here. These are Google's public TEST ids; to go live,
/// swap them for the real ones (and the app id in AndroidManifest.xml).
class AdConfig {
  AdConfig._();

  /// Must match com.google.android.gms.ads.APPLICATION_ID in AndroidManifest.xml.
  static const appId = 'ca-app-pub-3940256099942544~3347511713';
  static const bannerUnitId = 'ca-app-pub-3940256099942544/9214589741';
  static const interstitialUnitId = 'ca-app-pub-3940256099942544/1033173712';
  static const rewardedUnitId = 'ca-app-pub-3940256099942544/5224354917';
}
