import 'dart:math';
import 'dart:ui';

/// Game palette. Matches the launcher icon (orange band, teal accent).
abstract final class Palette {
  static const sidewalk = Color(0xFF3A3F45);
  static const sidewalkSeam = Color(0xFF32363C);
  static const asphalt = Color(0xFF24282C);
  static const laneDash = Color(0xCCF2EEE8);
  static const curbA = Color(0xFFEE7205);
  static const curbB = Color(0xFFF2EEE8);
  static const lampPost = Color(0xFF1B1E21);
  static const lampGlow = Color(0x55FFD27A);
  static const lampBulb = Color(0xFFFFE3A3);

  static const shirt = Color(0xFF1F9E8F);
  static const shirtDark = Color(0xFF167A6E);
  static const trousers = Color(0xFF2D3A4A);
  static const hair = Color(0xFF2B1D14);
  static const flag = Color(0xFFEE7205);
  static const flagPole = Color(0xFFD9D4CC);
  static const placard = Color(0xFFF2EEE8);
  static const placardInk = Color(0xFFEE7205);

  static const uniform = Color(0xFF24324A);
  static const uniformDark = Color(0xFF1A2436);
  static const shield = Color(0x99B8CCE0);
  static const shieldEdge = Color(0xFFDDE7F0);
  static const skinTones = [
    Color(0xFFF1C27D),
    Color(0xFFC68642),
    Color(0xFF8D5524),
    Color(0xFFE0AC69),
  ];

  static const barricade = Color(0xFFEE7205);
  static const barricadeStripe = Color(0xFFF2EEE8);
  static const barricadeLeg = Color(0xFF1B1E21);

  static const shadow = Color(0x55000000);
}

Paint _fill(Color c) => Paint()..color = c;

/// A marcher seen from behind, walking up the screen.
///
/// [c] is the feet centre, [h] the full figure height, [t] the walk clock in
/// seconds. The leader waves a flag; followers carry a placard.
void drawMarcher(
  Canvas canvas,
  Offset c,
  double h, {
  required double t,
  required Color skin,
  bool leader = false,
  double lift = 0,
}) {
  final u = h / 100; // 1 unit = 1% of figure height
  final step = sin(t * 11);
  final bob = (step.abs()) * 2.2 * u;

  // Shadow stays on the ground and shrinks while the figure is in the air.
  final shadowScale = 1 - (lift / (h * 1.2)).clamp(0.0, 0.5);
  canvas.drawOval(
    Rect.fromCenter(
        center: c, width: 46 * u * shadowScale, height: 12 * u * shadowScale),
    _fill(Palette.shadow),
  );

  final base = c.translate(0, -lift - bob);

  // Legs, alternating.
  final legPaint = _fill(Palette.trousers);
  for (final side in [-1.0, 1.0]) {
    final swing = step * side * 5 * u;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(base.dx + side * 7 * u - 5 * u, base.dy - 34 * u + swing,
            10 * u, 32 * u - swing),
        Radius.circular(5 * u),
      ),
      legPaint,
    );
  }

  // Torso.
  final torso = RRect.fromRectAndRadius(
    Rect.fromLTWH(base.dx - 17 * u, base.dy - 70 * u, 34 * u, 40 * u),
    Radius.circular(12 * u),
  );
  canvas.drawRRect(torso, _fill(Palette.shirt));
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(base.dx - 17 * u, base.dy - 40 * u, 34 * u, 10 * u),
      Radius.circular(6 * u),
    ),
    _fill(Palette.shirtDark),
  );

  // Head from behind: skin with a hair cap.
  final head = base.translate(0, -80 * u);
  canvas.drawCircle(head, 12 * u, _fill(skin));
  canvas.drawArc(
    Rect.fromCircle(center: head.translate(0, 1 * u), radius: 12.5 * u),
    pi * 1.05,
    pi * 0.9,
    true,
    _fill(Palette.hair),
  );
  canvas.drawCircle(head.translate(0, -2 * u), 10.5 * u, _fill(Palette.hair));

  if (leader) {
    _drawFlag(canvas, base, u, t, skin);
  } else {
    _drawPlacard(canvas, base, u, t);
  }
}

void _drawFlag(Canvas canvas, Offset base, double u, double t, Color skin) {
  // Raised right arm holding a pole with a waving flag.
  final shoulder = base.translate(14 * u, -64 * u);
  final hand = base.translate(26 * u, -96 * u);
  canvas.drawLine(
    shoulder,
    hand,
    Paint()
      ..color = Palette.shirt
      ..strokeWidth = 9 * u
      ..strokeCap = StrokeCap.round,
  );
  final poleTop = hand.translate(2 * u, -46 * u);
  canvas.drawLine(
    hand.translate(-1 * u, 10 * u),
    poleTop,
    Paint()
      ..color = Palette.flagPole
      ..strokeWidth = 3.2 * u
      ..strokeCap = StrokeCap.round,
  );
  final w = 40 * u, hgt = 26 * u;
  final path = Path()..moveTo(poleTop.dx, poleTop.dy);
  for (var i = 1; i <= 8; i++) {
    final x = poleTop.dx + w * i / 8;
    final y = poleTop.dy + sin(t * 9 + i * 0.8) * 3 * u * i / 8;
    path.lineTo(x, y);
  }
  for (var i = 8; i >= 0; i--) {
    final x = poleTop.dx + w * i / 8;
    final y = poleTop.dy + hgt + sin(t * 9 + i * 0.8) * 3 * u * i / 8;
    path.lineTo(x, y);
  }
  path.close();
  canvas.drawPath(path, _fill(Palette.flag));
  canvas.drawCircle(hand, 5.5 * u, _fill(skin));
}

void _drawPlacard(Canvas canvas, Offset base, double u, double t) {
  // Held off the left shoulder so it doesn't cover the marcher ahead.
  final sway = sin(t * 5) * 2 * u;
  final stickTop = base.translate(-30 * u + sway, -98 * u);
  canvas.drawLine(
    base.translate(-15 * u, -60 * u),
    stickTop.translate(0, 12 * u),
    Paint()
      ..color = Palette.flagPole
      ..strokeWidth = 3 * u,
  );
  final board = RRect.fromRectAndRadius(
    Rect.fromCenter(center: stickTop, width: 36 * u, height: 22 * u),
    Radius.circular(3 * u),
  );
  canvas.drawRRect(board, _fill(Palette.placard));
  // Abstract slogan strokes, no real text or symbols.
  final ink = Paint()
    ..color = Palette.placardInk
    ..strokeWidth = 3.4 * u
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(stickTop.translate(-11 * u, -4 * u),
      stickTop.translate(11 * u, -4 * u), ink);
  canvas.drawLine(stickTop.translate(-7 * u, 4 * u),
      stickTop.translate(7 * u, 4 * u), ink);
}

/// A riot officer facing the player, holding a clear shield.
/// [c] is the feet centre, [h] the figure height.
void drawOfficer(Canvas canvas, Offset c, double h,
    {required double t, required Color skin}) {
  final u = h / 100;
  canvas.drawOval(
    Rect.fromCenter(center: c, width: 54 * u, height: 12 * u),
    _fill(Palette.shadow),
  );
  final step = sin(t * 7) * 2 * u;

  // Legs.
  for (final side in [-1.0, 1.0]) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(c.dx + side * 8 * u - 6 * u, c.dy - 34 * u + step * side,
            12 * u, 33 * u),
        Radius.circular(5 * u),
      ),
      _fill(Palette.uniformDark),
    );
  }
  // Body.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(c.dx - 20 * u, c.dy - 74 * u, 40 * u, 44 * u),
      Radius.circular(12 * u),
    ),
    _fill(Palette.uniform),
  );
  // Head + cap with visor.
  final head = c.translate(0, -84 * u);
  canvas.drawCircle(head, 12 * u, _fill(skin));
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(head.dx - 14 * u, head.dy - 17 * u, 28 * u, 11 * u),
      Radius.circular(4 * u),
    ),
    _fill(Palette.uniformDark),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(head.dx - 15 * u, head.dy - 8 * u, 30 * u, 4 * u),
      Radius.circular(2 * u),
    ),
    _fill(Palette.uniformDark),
  );
  // Shield in front of the body.
  final shield = RRect.fromRectAndRadius(
    Rect.fromLTWH(c.dx - 25 * u, c.dy - 56 * u, 50 * u, 44 * u),
    Radius.circular(8 * u),
  );
  canvas.drawRRect(shield, _fill(Palette.shield));
  canvas.drawRRect(
    shield,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * u
      ..color = Palette.shieldEdge,
  );
  canvas.drawLine(
    Offset(c.dx - 20 * u, c.dy - 42 * u),
    Offset(c.dx + 20 * u, c.dy - 42 * u),
    Paint()
      ..color = Palette.shieldEdge
      ..strokeWidth = 2 * u,
  );
}

/// A striped sawhorse barricade. [r] is its full bounding box.
void drawBarricade(Canvas canvas, Rect r) {
  canvas.drawOval(
    Rect.fromCenter(
        center: Offset(r.center.dx, r.bottom),
        width: r.width * 0.95,
        height: r.height * 0.22),
    _fill(Palette.shadow),
  );
  final legW = r.width * 0.07;
  for (final x in [r.left + r.width * 0.16, r.right - r.width * 0.16 - legW]) {
    canvas.drawRect(Rect.fromLTWH(x, r.top + r.height * 0.3, legW, r.height * 0.7),
        _fill(Palette.barricadeLeg));
  }
  final beam = RRect.fromRectAndRadius(
    Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.5),
    Radius.circular(r.height * 0.08),
  );
  canvas.save();
  canvas.clipRRect(beam);
  canvas.drawRRect(beam, _fill(Palette.barricade));
  final stripe = _fill(Palette.barricadeStripe);
  final sw = r.height * 0.32;
  for (var x = r.left - r.height; x < r.right + r.height; x += sw * 2) {
    final p = Path()
      ..moveTo(x, r.top + r.height * 0.5)
      ..lineTo(x + sw, r.top + r.height * 0.5)
      ..lineTo(x + sw + r.height * 0.5, r.top)
      ..lineTo(x + r.height * 0.5, r.top)
      ..close();
    canvas.drawPath(p, stripe);
  }
  canvas.restore();
}
