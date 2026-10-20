import 'package:flutter/material.dart';
import 'package:flame/game.dart';

import 'game/kafila_game.dart';
import 'ui/overlays.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KafilaApp());
}

class KafilaApp extends StatelessWidget {
  const KafilaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kafila Run',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFFE85D04), useMaterial3: true),
      home: Scaffold(
        body: GameWidget<KafilaGame>.controlled(
          gameFactory: KafilaGame.new,
          overlayBuilderMap: {
            'start': (_, g) => StartOverlay(game: g),
            'gameover': (_, g) => GameOverOverlay(game: g),
            'hud': (_, g) => HudOverlay(game: g),
          },
          initialActiveOverlays: const ['start'],
        ),
      ),
    );
  }
}
