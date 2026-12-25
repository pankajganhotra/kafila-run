// ignore_for_file: deprecated_member_use -- flutter/material.dart deprecated in newest Flutter; migrate to material_ui separately
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flame/game.dart';

import 'brand.dart';
import 'game/kafila_game.dart';
import 'services/ads.dart';
import 'services/purchases.dart';
import 'ui/overlays.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Google Play Billing exists on Android only (not web, not iOS yet).
  final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Premium.instance = Premium(android ? PlayBilling() : null);
  runApp(const KafilaApp());
  // Consent + ad SDK start after the first frame; the game never waits on them.
  Ads.instance = AdMobAds();
  Ads.instance.init();
  Premium.instance.start();
}

class KafilaApp extends StatelessWidget {
  const KafilaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appName,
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
