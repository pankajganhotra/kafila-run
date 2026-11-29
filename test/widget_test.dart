import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kafila_run/game/kafila_game.dart';
import 'package:kafila_run/main.dart';
import 'package:kafila_run/services/play_games.dart';

class _FakePlayGames extends NoopPlayGames {
  final submitted = <int>[];
  @override
  Future<void> submitRun(int distance) async => submitted.add(distance);
}

KafilaGame _headlessGame() {
  final game = KafilaGame();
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
}
