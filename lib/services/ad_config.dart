/// Every AdMob ID lives here: the real Kafila Run IDs (AdMob account, TVC-6).
/// Google test ids, if ever needed for dev: ca-app-pub-3940256099942544/...
class AdConfig {
  AdConfig._();

  /// Must match com.google.android.gms.ads.APPLICATION_ID in AndroidManifest.xml.
  static const appId = 'ca-app-pub-1175295599866632~1615286102';
  static const bannerUnitId = 'ca-app-pub-1175295599866632/2297812381';
  static const interstitialUnitId = 'ca-app-pub-1175295599866632/8381196972';
  static const rewardedUnitId = 'ca-app-pub-1175295599866632/2465333347';
}
