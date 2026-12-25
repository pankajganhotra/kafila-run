// ignore_for_file: deprecated_member_use -- flutter/material.dart deprecated in newest Flutter; migrate to material_ui separately
import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/ads.dart';
import '../services/interstitial_policy.dart';
import '../services/play_games.dart';
import '../services/player.dart';
import '../services/purchases.dart';
import '../services/streak.dart';
import 'sprites.dart';

/// Kafila Run — an original 3-lane endless runner.
///
/// Theme is a generic street-march / protest-satire setting (a real-world
/// public theme). All visuals are original vector drawings (see sprites.dart).
/// No third-party sprites, characters, or branding are used.
class KafilaGame extends FlameGame with DragCallbacks, TapCallbacks {
  KafilaGame();

  static const int laneCount = 3;
  static const String bestKey = 'best_score';
  static const String sessionsKey = 'session_count';
  static const double invulnerableSeconds = 3;
  static const int _baseFollowers = 3;
  static const int _maxFollowers = 7;

  final Random _rng = Random();
  SharedPreferences? _prefs;

  late Runner runner;
  final List<Follower> _followers = [];

  /// World scroll speed in px/s, shared by the road and every obstacle.
  double speed = 0;
  double _spawnTimer = 0;
  double score = 0;
  int best = 0;
  bool newBest = false;
  bool running = false;
  bool _over = false;

  // --- ads ---
  static const InterstitialPolicy interstitialPolicy = InterstitialPolicy();
  int sessionNumber = 1;
  int _deaths = 0;
  double _runSeconds = 0;
  bool _continueUsed = false;
  bool _deathCounted = false;

  /// Score of a finished run whose Play Games submit waits on the continue offer,
  /// so a continued run is submitted once (with its final score), not twice.
  int? _pendingSubmit;

  /// Seconds of post-continue invulnerability left.
  double invulnerable = 0;

  /// Extra followers from a daily streak; set when a run starts.
  int _bonusFollowers = 0;

  /// True while a rewarded ad is on screen, so the game can't be restarted.
  bool adBusy = false;

  /// Rewarded "continue" is offered once per run, and only if an ad is loaded.
  bool get canContinue => _over && !_continueUsed && Ads.instance.rewardedReady;

  /// Seconds of screen shake left after a crash.
  double _shake = 0;

  // --- layout, all derived from screen size ---
  double get roadLeft => size.x * 0.11;
  double get roadRight => size.x * 0.89;
  double get laneWidth => (roadRight - roadLeft) / laneCount;
  List<double> get laneX =>
      [for (var i = 0; i < laneCount; i++) roadLeft + laneWidth * (i + 0.5)];
  double get groundY => size.y * 0.74;
  double get figureHeight => min(laneWidth * 0.95, size.y * 0.13);
  double get followerGap => figureHeight * 0.72;

  double get _baseSpeed => size.y * 0.5;
  double get _maxSpeed => size.y * 1.35;

  /// The road keeps rolling slowly behind the menus so the screen is never
  /// static, and freezes once the march is stopped.
  double get scrollSpeed => running ? speed : (_over ? 0 : _baseSpeed * 0.45);

  // --- input ---
  Vector2? _dragStart;

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    _dragStart = event.canvasPosition.clone();
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _dragStart = null;
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    super.onDragUpdate(event);
    if (!running || _dragStart == null) return;
    final delta = event.canvasEndPosition - _dragStart!;
    const threshold = 30.0;
    if (delta.x.abs() > delta.y.abs()) {
      if (delta.x > threshold) {
        _move(1);
      } else if (delta.x < -threshold) {
        _move(-1);
      }
    } else if (delta.y < -threshold) {
      _jump();
    }
  }

  /// Tap fallback for players who don't swipe: left/right third changes
  /// lane, middle third hops.
  @override
  void onTapUp(TapUpEvent event) {
    super.onTapUp(event);
    if (!running) return;
    final x = event.canvasPosition.x;
    if (x < size.x / 3) {
      _move(-1);
    } else if (x > size.x * 2 / 3) {
      _move(1);
    } else {
      _jump();
    }
  }

  void _move(int dir) {
    _dragStart = null;
    if (runner.moveLane(dir)) _buzz(HapticFeedback.selectionClick);
  }

  void _jump() {
    _dragStart = null;
    runner.jump();
  }

  // --- lifecycle ---

  void startGame() {
    children.whereType<Obstacle>().toList().forEach(remove);
    speed = _baseSpeed;
    _spawnTimer = 1.2; // a moment to get going before the first row

    score = 0;
    newBest = false;
    _over = false;
    _shake = 0;
    _runSeconds = 0;
    _continueUsed = false;
    _flushSubmit();
    _deathCounted = false;
    invulnerable = 0;
    runner.resetTo(1);
    final now = DateTime.now();
    final streak = Streak.instance.state;
    _bonusFollowers = streak.bonusFollowers(now);
    _setFollowers(_baseFollowers + _bonusFollowers);
    if (streak.openingShield(now)) invulnerable = invulnerableSeconds;
    running = true;
    overlays.remove('start');
    overlays.remove('gameover');
    if (!overlays.isActive('hud')) overlays.add('hud');
  }

  /// Makes the next restart eligible for a game-over interstitial.
  @visibleForTesting
  void armInterstitialForTest() {
    sessionNumber = 5;
    _deaths = 3;
    _runSeconds = 40;
  }

  void _flushSubmit() {
    final p = _pendingSubmit;
    _pendingSubmit = null;
    if (p != null) PlayGames.instance.submitRun(p);
  }

  @override
  void lifecycleStateChange(AppLifecycleState state) {
    super.lifecycleStateChange(state);
    // Leaving the app on the game-over screen must not lose the held score.
    if (state != AppLifecycleState.resumed) _flushSubmit();
    if (state == AppLifecycleState.resumed) Premium.instance.sync();
  }

  void gameOver() {
    running = false;
    _over = true;
    _shake = 0.35;
    final s = score.floor();
    if (!_deathCounted) {
      _deathCounted = true;
      _deaths++;
    }
    if (s > best) {
      newBest = true;
      best = s;
      _prefs?.setInt(bestKey, best); // fire-and-forget; best stays in memory
    }
    if (canContinue) {
      _pendingSubmit = s; // submitted on restart, or replaced if they continue
    } else {
      _pendingSubmit = null;
      PlayGames.instance.submitRun(s); // fire-and-forget; never blocks play
    }
    Streak.instance.recordRound();
    _buzz(HapticFeedback.heavyImpact);
    overlays.remove('hud');
    overlays.add('gameover');
  }

  /// Restart from the game-over screen. Shows a game-over interstitial first
  /// when the policy allows (every 3rd death, run > 30 s, not the first two
  /// sessions, 60 s since the last full-screen ad).
  Future<void> restartFromGameOver() async {
    if (adBusy) return;
    final due = !Premium.instance.owned &&
        interstitialPolicy.shouldShow(
      deathCount: _deaths,
      runSeconds: _runSeconds,
      sessionNumber: sessionNumber,
      now: DateTime.now(),
      lastFullScreenAd: Ads.instance.lastFullScreenAd,
    );
    if (due) {
      adBusy = true;
      try {
        await Ads.instance.showInterstitial();
      } catch (_) {
        // an ad failure must never block restarting
      } finally {
        adBusy = false;
      }
    }
    startGame();
  }

  /// Rewarded "continue run": on reward, resume at the same score with a
  /// short invulnerability window. Declining or a failed ad changes nothing.
  Future<void> continueRun() async {
    if (!canContinue || adBusy) return;
    adBusy = true;
    var earned = false;
    try {
      earned = await Ads.instance.showRewarded();
    } catch (_) {
      earned = false;
    } finally {
      adBusy = false;
    }
    if (!earned || !_over) return;
    _continueUsed = true;
    _pendingSubmit = null;
    children.whereType<Obstacle>().toList().forEach(remove);
    _spawnTimer = 1.2;
    invulnerable = invulnerableSeconds;
    _over = false;
    running = true;
    overlays.remove('gameover');
    if (!overlays.isActive('hud')) overlays.add('hud');
  }

  @override
  Color backgroundColor() => Palette.sidewalk;

  @override
  Future<void> onLoad() async {
    add(Street());
    runner = Runner();
    add(runner);
    _setFollowers(_baseFollowers);
    try {
      _prefs = await SharedPreferences.getInstance();
      await Streak.instance.load(_prefs);
      await Player.instance.load(_prefs);
      best = _prefs!.getInt(bestKey) ?? 0;
      sessionNumber = (_prefs!.getInt(sessionsKey) ?? 0) + 1;
      _prefs!.setInt(sessionsKey, sessionNumber);
    } catch (_) {
      // storage unavailable — play on with an in-memory best
    }
    // Silent and optional; a Play Games name only seeds an empty player name.
    PlayGames.instance.signIn().then((_) async =>
        Player.instance.adoptPlayGamesName(await PlayGames.instance.playerName()));
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_shake > 0) _shake = max(0, _shake - dt);
    if (!running) return;

    _runSeconds += dt;
    if (invulnerable > 0) invulnerable = max(0, invulnerable - dt);
    score += dt * 10;
    speed = min(_maxSpeed, speed + size.y * 0.012 * dt);
    _setFollowers(min(_maxFollowers, _baseFollowers + _bonusFollowers + score ~/ 150));

    _spawnTimer -= dt;
    if (_spawnTimer <= 0) {
      _spawnRow();
      // Rows arrive at a steady distance apart, a little closer over time.
      final gap = max(figureHeight * 2.4, size.y * (0.42 - score / 6000));
      _spawnTimer = gap / speed;
    }
  }

  @override
  void render(Canvas canvas) {
    if (_shake > 0) {
      final m = _shake * 22;
      canvas.save();
      canvas.translate((_rng.nextDouble() - 0.5) * m, (_rng.nextDouble() - 0.5) * m);
      super.render(canvas);
      canvas.restore();
    } else {
      super.render(canvas);
    }
  }

  /// One row of obstacles. At least one lane is always left open, and
  /// double rows only appear once the player has warmed up.
  void _spawnRow() {
    for (final lane in pickRowLanes(_rng, score)) {
      add(Obstacle(lane: lane, isLow: _rng.nextDouble() < 0.45));
    }
  }

  @visibleForTesting
  static List<int> pickRowLanes(Random rng, double score) {
    final lanes = List<int>.generate(laneCount, (i) => i)..shuffle(rng);
    final count = (score > 120 && rng.nextDouble() < 0.35) ? 2 : 1;
    return lanes.take(count).toList();
  }

  void _setFollowers(int n) {
    while (_followers.length > n) {
      _followers.removeLast().removeFromParent();
    }
    while (_followers.length < n) {
      final f = Follower(_followers.length, _rng.nextInt(Palette.skinTones.length));
      _followers.add(f);
      add(f);
    }
  }

  double followerTargetX(int index) =>
      index == 0 ? runner.position.x : _followers[index - 1].position.x;

  static void _buzz(Future<void> Function() haptic) {
    try {
      haptic().catchError((_) {});
    } catch (_) {
      // no platform binding (tests) — skip haptics
    }
  }
}

/// Road, sidewalks, curbs and street lamps, scrolling with the march.
class Street extends Component with HasGameReference<KafilaGame> {
  Street() : super(priority: -10);

  double _offset = 0;

  @override
  void update(double dt) {
    _offset += game.scrollSpeed * dt;
  }

  @override
  void render(Canvas canvas) {
    final g = game;
    final w = g.size.x, h = g.size.y;
    final left = g.roadLeft, right = g.roadRight;

    // Sidewalk paving seams.
    final seam = Paint()
      ..color = Palette.sidewalkSeam
      ..strokeWidth = 2;
    const tile = 46.0;
    for (var y = (_offset % tile) - tile; y < h; y += tile) {
      canvas.drawLine(Offset(0, y), Offset(left, y), seam);
      canvas.drawLine(Offset(right, y), Offset(w, y), seam);
    }

    // Asphalt.
    canvas.drawRect(Rect.fromLTRB(left, 0, right, h), Paint()..color = Palette.asphalt);

    // Painted curbs.
    const curbW = 7.0, block = 34.0;
    var i = 0;
    for (var y = (_offset % (block * 2)) - block * 2; y < h; y += block, i++) {
      final c = i.isEven ? Palette.curbA : Palette.curbB;
      final p = Paint()..color = c;
      canvas.drawRect(Rect.fromLTWH(left - curbW, y, curbW, block), p);
      canvas.drawRect(Rect.fromLTWH(right, y, curbW, block), p);
    }

    // Lane dashes.
    final dash = Paint()..color = Palette.laneDash;
    const dashLen = 38.0, dashGap = 34.0;
    for (var l = 1; l < KafilaGame.laneCount; l++) {
      final x = left + g.laneWidth * l;
      for (var y = (_offset % (dashLen + dashGap)) - dashLen - dashGap; y < h; y += dashLen + dashGap) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x - 2.5, y, 5, dashLen), const Radius.circular(2.5)),
          dash,
        );
      }
    }

    // Street lamps on both sidewalks.
    const lampGap = 260.0;
    for (var y = (_offset % lampGap) - lampGap; y < h + lampGap; y += lampGap) {
      for (final x in [left * 0.42, w - left * 0.42]) {
        canvas.drawCircle(Offset(x, y), left * 0.32, Paint()..color = Palette.lampGlow);
        canvas.drawCircle(Offset(x, y), 3.5, Paint()..color = Palette.lampBulb);
      }
    }

    // Soft fade at the top so obstacles emerge rather than pop in.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h * 0.16),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xCC15181B), Color(0x0015181B)],
        ).createShader(Rect.fromLTWH(0, 0, w, h * 0.16)),
    );
  }
}

/// The march leader. Position is the feet centre.
class Runner extends PositionComponent with HasGameReference<KafilaGame> {
  Runner() : super(anchor: Anchor.bottomCenter, priority: 5);

  int lane = 1;
  double _targetX = 0;
  bool jumping = false;
  double _jumpT = 0;
  double _clock = 0;
  double lift = 0;
  static const double _jumpDur = 0.6;

  @override
  Future<void> onLoad() async => resetTo(1);

  void resetTo(int l) {
    lane = l;
    _targetX = game.laneX[l];
    position = Vector2(_targetX, game.groundY);
    jumping = false;
    _jumpT = 0;
    lift = 0;
  }

  /// Returns true when the lane actually changed.
  bool moveLane(int dir) {
    final next = (lane + dir).clamp(0, KafilaGame.laneCount - 1);
    if (next == lane) return false;
    lane = next;
    _targetX = game.laneX[lane];
    return true;
  }

  void jump() {
    if (jumping) return;
    jumping = true;
    _jumpT = 0;
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isMounted) {
      _targetX = game.laneX[lane];
      position.y = game.groundY;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (game.scrollSpeed > 0) _clock += dt;
    position.x += (_targetX - position.x) * min(1, dt * 16);
    position.y = game.groundY;

    if (jumping) {
      _jumpT += dt;
      final p = (_jumpT / _jumpDur).clamp(0.0, 1.0);
      lift = sin(p * pi) * game.figureHeight * 0.75;
      if (_jumpT >= _jumpDur) {
        jumping = false;
        lift = 0;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    // Drawn in game coordinates; undo the component's own transform.
    // Blink while invulnerable after a rewarded continue.
    if (game.invulnerable > 0 && (game.invulnerable * 10).floor().isOdd) return;
    canvas.save();
    canvas.translate(-position.x + size.x * anchor.x, -position.y + size.y * anchor.y);
    drawMarcher(canvas, Offset(position.x, position.y), game.figureHeight,
        t: _clock, skin: Palette.skinTones[0], leader: true, lift: lift);
    canvas.restore();
  }
}

/// A marcher trailing the leader. Purely visual; the caravan grows with score.
class Follower extends PositionComponent with HasGameReference<KafilaGame> {
  // Lower on screen means nearer the viewer, so later followers draw on top.
  Follower(this.index, this.skinIndex) : super(priority: 6 + index);

  final int index;
  final int skinIndex;
  double _clock = 0;

  @override
  Future<void> onLoad() async {
    position = Vector2(game.followerTargetX(index), _y);
    _clock = index * 0.37; // out of step with each other
  }

  double get _y => game.groundY + game.followerGap * (index + 1);

  @override
  void update(double dt) {
    super.update(dt);
    if (game.scrollSpeed > 0) _clock += dt;
    final tx = game.followerTargetX(index);
    position.x += (tx - position.x) * min(1, dt * 9);
    position.y = _y;
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(-position.x, -position.y);
    drawMarcher(canvas, Offset(position.x, position.y), game.figureHeight * 0.88,
        t: _clock, skin: Palette.skinTones[skinIndex]);
    canvas.restore();
  }
}

/// An obstacle walking down the road. `isLow` barricades can be hopped;
/// officers must be dodged. Position is the feet centre.
class Obstacle extends PositionComponent with HasGameReference<KafilaGame> {
  Obstacle({required this.lane, required this.isLow}) : super(priority: 3);

  final int lane;
  final bool isLow;
  late final Color _skin;
  double _clock = 0;

  @override
  Future<void> onLoad() async {
    _skin = Palette.skinTones[Random().nextInt(Palette.skinTones.length)];
    position = Vector2(game.laneX[lane], -game.figureHeight * 0.2);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.running) return; // world freezes once the march is stopped
    _clock += dt;
    position.y += game.speed * dt;
    if (position.y > game.size.y + game.figureHeight * 1.5) {
      removeFromParent();
      return;
    }
    _checkHit();
  }

  void _checkHit() {
    if (game.invulnerable > 0) return;
    final r = game.runner;
    if (r.lane != lane) return;
    final dy = (position.y - r.position.y).abs();
    final reach = game.figureHeight * (isLow ? 0.3 : 0.4);
    if (dy < reach) {
      // A hop clears barricades, but only once the runner is off the ground.
      if (isLow && r.lift > game.figureHeight * 0.18) return;
      game.gameOver();
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.translate(-position.x, -position.y);
    final h = game.figureHeight;
    final feet = Offset(position.x, position.y);
    if (isLow) {
      final w = game.laneWidth * 0.78;
      drawBarricade(canvas, Rect.fromLTWH(feet.dx - w / 2, feet.dy - h * 0.42, w, h * 0.42));
    } else {
      drawOfficer(canvas, feet, h, t: _clock, skin: _skin);
    }
    canvas.restore();
  }
}
