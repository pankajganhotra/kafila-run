/// Play Games Services IDs. Create them in Play Console → Play Games Services
/// → Configuration, paste them here, and set `app_id` in
/// android/app/src/main/res/values/games_ids.xml. While any value is empty the
/// feature stays off and the game plays exactly as before.
class PlayGamesIds {
  PlayGamesIds._();

  static const String leaderboardDistance = '';

  static const String achFirstRun = '';
  static const String achDistance250 = '';
  static const String achDistance500 = '';
  static const String achDistance1000 = '';

  static bool get configured =>
      leaderboardDistance.isNotEmpty &&
      achFirstRun.isNotEmpty &&
      achDistance250.isNotEmpty &&
      achDistance500.isNotEmpty &&
      achDistance1000.isNotEmpty;
}
