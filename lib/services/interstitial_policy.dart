/// Decides when a game-over interstitial may show. Pure, so it is unit-tested.
class InterstitialPolicy {
  const InterstitialPolicy({
    this.everyNthDeath = 3,
    this.minRunSeconds = 30,
    this.minSessions = 3,
    this.minGap = const Duration(seconds: 60),
  });

  final int everyNthDeath;
  final double minRunSeconds;

  /// Sessions (app launches) before any interstitial; "never first 2 sessions".
  final int minSessions;
  final Duration minGap;

  bool shouldShow({
    required int deathCount,
    required double runSeconds,
    required int sessionNumber,
    required DateTime now,
    DateTime? lastFullScreenAd,
  }) {
    if (sessionNumber < minSessions) return false;
    if (deathCount <= 0 || deathCount % everyNthDeath != 0) return false;
    if (runSeconds <= minRunSeconds) return false;
    if (lastFullScreenAd != null && now.difference(lastFullScreenAd) < minGap) {
      return false;
    }
    return true;
  }
}
