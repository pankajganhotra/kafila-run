import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kafila_run/game/kafila_game.dart';
import 'package:kafila_run/main.dart';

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
}
