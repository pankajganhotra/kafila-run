import 'package:flutter/foundation.dart';
import 'package:games_services/games_services.dart';

import 'play_games_ids.dart';

/// Thin wrapper over Google Play Games Services. Sign-in is optional and every
/// call swallows failure, so the game stays fully playable offline and signed
/// out. Swap [PlayGames.instance] in tests.
abstract class PlayGames {
  static PlayGames instance = PlayGamesIds.configured
      ? _GamesServicesPlayGames()
      : NoopPlayGames();

  bool get signedIn;
  Future<void> signIn();

  /// Play Games display name when signed in, else null. Stays on the phone.
  Future<String?> playerName();
  Future<void> submitRun(int distance);
  Future<void> showLeaderboard();
  Future<void> showAchievements();
}

class NoopPlayGames extends PlayGames {
  @override
  bool get signedIn => false;
  @override
  Future<void> signIn() async {}
  @override
  Future<String?> playerName() async => null;
  @override
  Future<void> submitRun(int distance) async {}
  @override
  Future<void> showLeaderboard() async {}
  @override
  Future<void> showAchievements() async {}
}

class _GamesServicesPlayGames extends PlayGames {
  bool _signedIn = false;

  @override
  bool get signedIn => _signedIn;

  @override
  Future<void> signIn() async {
    try {
      await GamesServices.signIn();
      _signedIn = await GamesServices.isSignedIn;
    } catch (e) {
      debugPrint('Play Games sign-in failed: $e');
      _signedIn = false;
    }
  }

  @override
  Future<String?> playerName() async {
    if (!_signedIn) return null;
    try {
      return await GamesServices.getPlayerName();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> submitRun(int distance) async {
    if (!_signedIn) return;
    try {
      await GamesServices.submitScore(
        score: Score(
          androidLeaderboardID: PlayGamesIds.leaderboardDistance,
          value: distance,
        ),
      );
      await _unlock(PlayGamesIds.achFirstRun);
      if (distance >= 250) await _unlock(PlayGamesIds.achDistance250);
      if (distance >= 500) await _unlock(PlayGamesIds.achDistance500);
      if (distance >= 1000) await _unlock(PlayGamesIds.achDistance1000);
    } catch (e) {
      debugPrint('Play Games submit failed: $e');
    }
  }

  Future<void> _unlock(String id) =>
      GamesServices.unlock(achievement: Achievement(androidID: id));

  @override
  Future<void> showLeaderboard() async {
    if (!_signedIn) await signIn();
    if (!_signedIn) return;
    try {
      await GamesServices.showLeaderboards(
          androidLeaderboardID: PlayGamesIds.leaderboardDistance);
    } catch (e) {
      debugPrint('Play Games leaderboard failed: $e');
    }
  }

  @override
  Future<void> showAchievements() async {
    if (!_signedIn) await signIn();
    if (!_signedIn) return;
    try {
      await GamesServices.showAchievements();
    } catch (e) {
      debugPrint('Play Games achievements failed: $e');
    }
  }
}
