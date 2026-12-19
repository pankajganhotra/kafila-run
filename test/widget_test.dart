import 'dart:math';

import 'package:flame/components.dart' show Vector2;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kafila_run/game/kafila_game.dart';
import 'package:kafila_run/main.dart';
import 'package:kafila_run/services/ads.dart';
import 'package:kafila_run/services/interstitial_policy.dart';
import 'package:kafila_run/services/play_games.dart';

class _FakePlayGames extends NoopPlayGames {
  final submitted = <int>[];
  @override
  Future<void> submitRun(int distance) async => submitted.add(distance);
}

class _FakeAds extends NoopAds {
  _FakeAds({this.reward = true});
  final bool reward;
  bool ready = true;
  int rewardedShown = 0;
  @override
  bool get rewardedReady => ready;
  @override
  Future<bool> showRewarded() async {
    rewardedShown++;
    ready = false;
    return reward;
  }
}

KafilaGame _headlessGame() {
  final game = KafilaGame();
  game.onGameResize(Vector2(400, 800));
  for (final name in ['start', 'hud', 'gameover']) {
    game.overlays.addEntry(name, (_, _) => const SizedBox());
  }
  return game;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('app boots with start overlay', (WidgetTester tester) async {
    await tester.pumpWidget(const KafilaApp());
    await tester.pump();
    expect(find.text('START'), findsOneWidget);
  });

  test('best score loads from storage and persists a new high', () async {
    SharedPreferences.setMockInitialValues({KafilaGame.bestKey: 42});
    final game = _headlessGame();
    await game.onLoad();
    expect(game.best, 42);

    game.score = 100.7;
    game.gameOver();
    expect(game.best, 100);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(KafilaGame.bestKey), 100);
  });

  test('every obstacle row leaves at least one lane open', () {
    final rng = Random(7);
    for (var i = 0; i < 5000; i++) {
      final lanes = KafilaGame.pickRowLanes(rng, i.toDouble());
      expect(lanes, isNotEmpty);
      expect(lanes.length, lessThan(KafilaGame.laneCount));
      expect(lanes.toSet().length, lanes.length);
    }
  });

  test('no double rows before the warm-up score', () {
    final rng = Random(3);
    for (var i = 0; i < 2000; i++) {
      expect(KafilaGame.pickRowLanes(rng, 50), hasLength(1));
    }
  });

  test('lower score does not overwrite stored best', () async {
    SharedPreferences.setMockInitialValues({KafilaGame.bestKey: 42});
    final game = _headlessGame();
    await game.onLoad();

    game.score = 10;
    game.gameOver();
    expect(game.best, 42);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(KafilaGame.bestKey), 42);
  });

  test('every finished run is submitted to Play Games', () async {
    final fake = _FakePlayGames();
    PlayGames.instance = fake;
    final game = _headlessGame();
    await game.onLoad();
    game.score = 321.9;
    game.gameOver();
    expect(fake.submitted, [321]);
    PlayGames.instance = NoopPlayGames();
  });

  group('interstitial policy', () {
    const p = InterstitialPolicy();
    final now = DateTime(2026, 1, 1, 12);
    bool ok({int deaths = 3, double secs = 40, int session = 3, DateTime? last}) =>
        p.shouldShow(
            deathCount: deaths,
            runSeconds: secs,
            sessionNumber: session,
            now: now,
            lastFullScreenAd: last);

    test('shows on every 3rd death only', () {
      expect(ok(deaths: 3), isTrue);
      expect(ok(deaths: 6), isTrue);
      expect(ok(deaths: 1), isFalse);
      expect(ok(deaths: 2), isFalse);
      expect(ok(deaths: 4), isFalse);
    });
    test('needs a run longer than 30 s', () {
      expect(ok(secs: 30), isFalse);
      expect(ok(secs: 31), isTrue);
    });
    test('never in the first two sessions', () {
      expect(ok(session: 1), isFalse);
      expect(ok(session: 2), isFalse);
      expect(ok(session: 3), isTrue);
    });
    test('60 s minimum gap after any full-screen ad', () {
      expect(ok(last: now.subtract(const Duration(seconds: 59))), isFalse);
      expect(ok(last: now.subtract(const Duration(seconds: 60))), isTrue);
    });
  });

  group('rewarded continue', () {
    tearDown(() => Ads.instance = NoopAds());

    test('resumes with invulnerability, once per run', () async {
      final ads = _FakeAds();
      Ads.instance = ads;
      final game = _headlessGame();
      await game.onLoad();
      game.startGame();
      game.score = 50;
      game.gameOver();
      expect(game.canContinue, isTrue);

      await game.continueRun();
      expect(game.running, isTrue);
      expect(game.invulnerable, KafilaGame.invulnerableSeconds);
      expect(game.score, 50);

      game.gameOver();
      ads.ready = true; // even with another ad loaded
      expect(game.canContinue, isFalse);
      await game.continueRun();
      expect(ads.rewardedShown, 1);
      expect(game.running, isFalse);
    });

    test('a continued run is submitted to Play Games once, with its final score', () async {
      final fake = _FakePlayGames();
      PlayGames.instance = fake;
      Ads.instance = _FakeAds();
      final game = _headlessGame();
      await game.onLoad();
      game.startGame();
      game.score = 50;
      game.gameOver();
      expect(fake.submitted, isEmpty); // held while the continue offer is open
      await game.continueRun();
      game.score = 80;
      game.gameOver();
      expect(fake.submitted, [80]);
      PlayGames.instance = NoopPlayGames();
    });

    test('held score is submitted when the app is paused on game over', () async {
      final fake = _FakePlayGames();
      PlayGames.instance = fake;
      Ads.instance = _FakeAds();
      final game = _headlessGame();
      await game.onLoad();
      game.startGame();
      game.score = 60;
      game.gameOver();
      expect(fake.submitted, isEmpty);
      game.lifecycleStateChange(AppLifecycleState.paused);
      expect(fake.submitted, [60]);
      PlayGames.instance = NoopPlayGames();
    });

    test('declined continue is submitted on restart', () async {
      final fake = _FakePlayGames();
      PlayGames.instance = fake;
      Ads.instance = _FakeAds();
      final game = _headlessGame();
      await game.onLoad();
      game.startGame();
      game.score = 40;
      game.gameOver();
      game.startGame();
      expect(fake.submitted, [40]);
      PlayGames.instance = NoopPlayGames();
    });

    test('skipped ad leaves the game over', () async {
      Ads.instance = _FakeAds(reward: false);
      final game = _headlessGame();
      await game.onLoad();
      game.startGame();
      game.gameOver();
      await game.continueRun();
      expect(game.running, isFalse);
    });

    test('not offered when no ad is loaded', () async {
      Ads.instance = _FakeAds()..ready = false;
      final game = _headlessGame();
      await game.onLoad();
      game.startGame();
      game.gameOver();
      expect(game.canContinue, isFalse);
    });
  });
}
