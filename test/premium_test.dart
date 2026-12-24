import 'dart:async';

import 'package:flame/components.dart' show Vector2;
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:kafila_run/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kafila_run/game/kafila_game.dart';
import 'package:kafila_run/services/ads.dart';
import 'package:kafila_run/services/purchases.dart';

class _Billing implements Billing {
  final _c = StreamController<List<Bought>>.broadcast();
  List<Bought>? inPlay = [];
  final finished = <String>[];
  @override
  Stream<List<Bought>> get updates => _c.stream;
  @override
  Future<Map<String, String>> prices(Set<String> skus) async => {premiumSku: '₹149.00'};
  @override
  Future<List<Bought>?> owned() async => inPlay;
  @override
  Future<bool> buy(String sku) async => true;
  @override
  Future<void> finish(Bought b) async => finished.add(b.sku);
  void send(List<Bought> l) => _c.add(l);
}

class _CountingAds extends NoopAds {
  int interstitials = 0;
  @override
  Future<void> showInterstitial() async => interstitials++;
  @override
  Future<BannerAd?> loadBanner(int widthDp) async => null;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    Ads.instance = NoopAds();
    Premium.instance = Premium();
  });

  test('purchase turns premium on, acknowledges it, and survives a restart', () async {
    final b = _Billing();
    final p = Premium(b);
    await p.start();
    expect(p.owned, isFalse);
    expect(p.price, '₹149.00');

    b.send([const Bought(premiumSku, BuyState.paid, finish: true)]);
    await Future<void>.delayed(Duration.zero);
    expect(p.owned, isTrue);
    expect(b.finished, [premiumSku]);

    final again = Premium(_Billing()..inPlay = null); // Play unreachable
    await again.start();
    expect(again.owned, isTrue); // saved flag, never "owns nothing"
  });

  test('restore finds an earlier purchase; refund clears it', () async {
    final b = _Billing()..inPlay = [const Bought(premiumSku, BuyState.paid)];
    final p = Premium(b);
    await p.start();
    expect(p.owned, isTrue);
    b.inPlay = [];
    await p.restore();
    expect(p.owned, isFalse);
  });

  test('pending payment does not remove ads yet', () async {
    final b = _Billing();
    final p = Premium(b);
    await p.start();
    b.send([const Bought(premiumSku, BuyState.pending)]);
    await Future<void>.delayed(Duration.zero);
    expect(p.pending, isTrue);
    expect(p.owned, isFalse);
  });

  Future<KafilaGame> game() async {
    final g = KafilaGame();
    g.onGameResize(Vector2(400, 800));
    for (final n in ['start', 'hud', 'gameover']) {
      g.overlays.addEntry(n, (_, _) => const SizedBox());
    }
    await g.onLoad();
    return g;
  }

  test('premium skips the game-over interstitial; free player sees it', () async {
    final ads = _CountingAds();
    Ads.instance = ads;
    for (final premium in [false, true]) {
      final p = Premium(_Billing()
        ..inPlay = [if (premium) const Bought(premiumSku, BuyState.paid)]);
      await p.start();
      Premium.instance = p;
      final g = await game();
      g.startGame();
      g.gameOver();
      g.armInterstitialForTest();
      await g.restartFromGameOver();
      expect(ads.interstitials, premium ? 0 : 1);
      ads.interstitials = 0;
    }
  });

  for (final premium in [false, true]) {
    testWidgets('menu banner is ${premium ? 'not ' : ''}requested', (t) async {
      final ads = _BannerAds();
      Ads.instance = ads;
      final p = Premium(_Billing()
        ..inPlay = [if (premium) const Bought(premiumSku, BuyState.paid)]);
      await t.runAsync(() => p.start(null));
      Premium.instance = p;
      await t.pumpWidget(const KafilaApp());
      await t.pump();
      expect(ads.bannerRequests, premium ? 0 : 1);
    });
  }
}

class _BannerAds extends NoopAds {
  int bannerRequests = 0;
  @override
  Future<BannerAd?> loadBanner(int widthDp) async {
    bannerRequests++;
    return null;
  }
}
