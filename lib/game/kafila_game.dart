import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kafila Run — an original 3-lane endless runner.
///
/// Theme is a generic street-march / protest-satire setting (a real-world
/// public theme). All visuals here are original: drawn shapes plus generic
/// system emoji. No third-party sprites, characters, or branding are used.
class KafilaGame extends FlameGame with DragCallbacks {
  KafilaGame();

  static const int laneCount = 3;
  static const double _baseSpeed = 260; // px/s obstacles fall
  static const double _spawnEveryStart = 1.05; // seconds
  static const String bestKey = 'best_score';

  final Random _rng = Random();
  SharedPreferences? _prefs;

  late Runner runner;
  double _speed = _baseSpeed;
  double _spawnTimer = 0;
  double _spawnEvery = _spawnEveryStart;
  double score = 0;
  int best = 0;
  bool running = false;

  // Lane center x positions, computed from size.
  List<double> get laneX {
    final w = size.x;
    return [w * 0.25, w * 0.5, w * 0.75];
  }

  double get groundY => size.y - 150;

  // --- drag handling (swipe) ---
  Vector2? _dragStart;

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    _dragStart = event.localPosition.clone();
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
    final cur = event.canvasEndPosition;
    final delta = cur - _dragStart!;
    const threshold = 36.0;
    if (delta.x.abs() > delta.y.abs()) {
      if (delta.x > threshold) {
        runner.moveLane(1);
        _dragStart = null;
      } else if (delta.x < -threshold) {
        runner.moveLane(-1);
        _dragStart = null;
      }
    } else if (delta.y < -threshold) {
      runner.jump();
      _dragStart = null;
    }
  }

  void startGame() {
    // reset
    children.whereType<Obstacle>().toList().forEach(remove);
    _speed = _baseSpeed;
    _spawnEvery = _spawnEveryStart;
    _spawnTimer = 0;
    score = 0;
    runner.resetTo(1);
    running = true;
    overlays.remove('start');
    overlays.remove('gameover');
    if (!overlays.isActive('hud')) overlays.add('hud');
  }

  void gameOver() {
    running = false;
    final s = score.floor();
    if (s > best) {
      best = s;
      _prefs?.setInt(bestKey, best); // fire-and-forget; best stays in memory
    }
    overlays.remove('hud');
    overlays.add('gameover');
  }

  @override
  Future<void> onLoad() async {
    runner = Runner();
    add(runner);
    try {
      _prefs = await SharedPreferences.getInstance();
      best = _prefs!.getInt(bestKey) ?? 0;
    } catch (_) {
      // storage unavailable — play on with an in-memory best
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!running) return;

    score += dt * 10;
    _speed += dt * 7; // ramp difficulty
    _spawnEvery = max(0.45, _spawnEveryStart - score / 900);

    _spawnTimer += dt;
    if (_spawnTimer >= _spawnEvery) {
      _spawnTimer = 0;
      _spawnObstacle();
    }
  }

  void _spawnObstacle() {
    final lane = _rng.nextInt(laneCount);
    final isLow = _rng.nextBool(); // low = jumpable barricade
    add(Obstacle(lane: lane, isLow: isLow, fallSpeed: _speed));
  }
}

/// The player — an original drawn capsule with a generic emoji marker.
class Runner extends PositionComponent with HasGameReference<KafilaGame> {
  Runner() : super(size: Vector2(64, 86), anchor: Anchor.center);

  int lane = 1;
  double _targetX = 0;
  bool jumping = false;
  double _jumpT = 0;
  static const double _jumpDur = 0.55;

  final _text = TextComponent(
    text: '✊',
    anchor: Anchor.center,
    textRenderer: TextPaint(style: const TextStyle(fontSize: 40)),
  );

  @override
  Future<void> onLoad() async {
    add(_text);
    resetTo(1);
  }

  void resetTo(int l) {
    lane = l;
    _targetX = game.laneX[l];
    position = Vector2(_targetX, game.groundY);
    jumping = false;
    _jumpT = 0;
  }

  void moveLane(int dir) {
    lane = (lane + dir).clamp(0, KafilaGame.laneCount - 1);
    _targetX = game.laneX[lane];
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
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _text.position = size / 2;
    // smooth lane slide
    position.x += (_targetX - position.x) * min(1, dt * 14);

    if (jumping) {
      _jumpT += dt;
      final p = (_jumpT / _jumpDur).clamp(0.0, 1.0);
      // parabola hop
      final lift = sin(p * pi) * 70;
      position.y = game.groundY - lift;
      if (_jumpT >= _jumpDur) {
        jumping = false;
        position.y = game.groundY;
      }
    } else {
      position.y = game.groundY;
    }
  }

  @override
  void render(Canvas canvas) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.x, size.y),
      const Radius.circular(18),
    );
    canvas.drawRRect(rect, Paint()..color = const Color(0xFF2A9D8F));
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFF14746B),
    );
    super.render(canvas);
  }
}

/// An obstacle — original drawn block with a generic emoji marker.
/// `isLow` obstacles can be cleared by jumping; tall ones must be dodged.
class Obstacle extends PositionComponent with HasGameReference<KafilaGame> {
  Obstacle({required this.lane, required this.isLow, required this.fallSpeed})
      : super(anchor: Anchor.center);

  final int lane;
  final bool isLow;
  final double fallSpeed;
  bool _scored = false;

  late final TextComponent _marker;

  @override
  Future<void> onLoad() async {
    size = isLow ? Vector2(72, 46) : Vector2(72, 92);
    position = Vector2(game.laneX[lane], -size.y);
    _marker = TextComponent(
      text: isLow ? '🚧' : '👮',
      anchor: Anchor.center,
      position: size / 2,
      textRenderer: TextPaint(style: TextStyle(fontSize: isLow ? 30 : 40)),
    );
    add(_marker);
  }

  @override
  void update(double dt) {
    super.update(dt);
    position.y += fallSpeed * dt;

    // passed the runner -> count as dodged
    if (!_scored && position.y > game.groundY + 60) {
      _scored = true;
    }
    if (position.y > game.size.y + size.y) {
      removeFromParent();
      return;
    }
    _checkHit();
  }

  void _checkHit() {
    final r = game.runner;
    if (r.lane != lane) return;
    // vertical overlap at the runner band
    final dy = (position.y - r.position.y).abs();
    final hitBand = (size.y / 2 + r.size.y / 2) - 18;
    if (dy < hitBand) {
      // a jump clears LOW obstacles only
      if (isLow && r.jumping) return;
      game.gameOver();
    }
  }

  @override
  void render(Canvas canvas) {
    final color = isLow ? const Color(0xFFF4A261) : const Color(0xFFE63946);
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.x, size.y),
      const Radius.circular(12),
    );
    canvas.drawRRect(rect, Paint()..color = color);
    super.render(canvas);
  }
}
