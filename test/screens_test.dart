import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kafila_run/main.dart';
import 'package:kafila_run/services/player.dart';
import 'package:kafila_run/services/purchases.dart';
import 'package:kafila_run/services/streak.dart';

class _Billing implements Billing {
  @override
  Stream<List<Bought>> get updates => const Stream.empty();
  @override
  Future<Map<String, String>> prices(Set<String> skus) async => {premiumSku: '₹149.00'};
  @override
  Future<List<Bought>?> owned() async => [];
  @override
  Future<bool> buy(String sku) async => true;
  @override
  Future<void> finish(Bought b) async {}
}

/// Renders the home, player and premium screens at phone size into
/// build/screens/*.png (the screenshots workflow uploads them).
void main() {
  final key = GlobalKey();
  Future<void> shot(WidgetTester t, String name) async {
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final f = File('build/screens/$name.png')..createSync(recursive: true);
      f.writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  testWidgets('screens at 390x844', (t) async {
    final font = FontLoader('Fredoka')
      ..addFont(rootBundle.load('assets/fonts/Fredoka.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await Streak.instance.load(prefs);
    final now = DateTime.now();
    for (var d = 3; d >= 0; d--) {
      if (d == 1) continue; // one missed day shows as an open circle
      Streak.instance.recordRound(now.subtract(Duration(days: d)));
    }
    await Player.instance.load(prefs);
    await Player.instance.setName('Asha K');
    Premium.instance = Premium(_Billing());
    await Premium.instance.start(prefs);

    await t.pumpWidget(RepaintBoundary(key: key, child: const KafilaApp()));
    await t.pump(const Duration(milliseconds: 500));
    await shot(t, 'home');

    await t.tap(find.text('Asha K'));
    await t.pump(const Duration(milliseconds: 600));
    await shot(t, 'player');
    await t.tapAt(const Offset(195, 60));
    await t.pump(const Duration(milliseconds: 600));

    await t.tap(find.text('Remove ads'));
    await t.pump(const Duration(milliseconds: 600));
    await shot(t, 'premium');
    expect(find.text('REMOVE ADS  ₹149.00'), findsOneWidget);
  });
}
