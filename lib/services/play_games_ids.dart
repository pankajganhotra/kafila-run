/// Play Games Services IDs from Play Console, Play Games Services, Configuration.
/// The matching app id is in android/app/src/main/res/values/games_ids.xml.
class PlayGamesIds {
  PlayGamesIds._();

  static const String leaderboardDistance = 'CgkIyO-A6YMJEAIQAA';

  static const String achFirstRun = 'CgkIyO-A6YMJEAIQAQ';
  static const String achDistance250 = 'CgkIyO-A6YMJEAIQAg';
  static const String achDistance500 = 'CgkIyO-A6YMJEAIQAw';
  static const String achDistance1000 = 'CgkIyO-A6YMJEAIQBA';

  static bool get configured =>
      leaderboardDistance.isNotEmpty &&
      achFirstRun.isNotEmpty &&
      achDistance250.isNotEmpty &&
      achDistance500.isNotEmpty &&
      achDistance1000.isNotEmpty;
}
