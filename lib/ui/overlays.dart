// ignore_for_file: deprecated_member_use -- flutter/material.dart deprecated in newest Flutter; migrate to material_ui separately
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../brand.dart';
import '../game/kafila_game.dart';
import '../services/ads.dart';
import '../services/play_games.dart';
import '../services/play_games_ids.dart';
import '../services/purchases.dart';
import 'menu_extras.dart';

const _orange = Color(0xFFEE7205);
const _teal = Color(0xFF5CC2B5);
const _ink = Color(0xFFF2EEE8);
const _muted = Color(0xFFB9BEC2);

/// Fredoka is a variable font, so weight is set through the `wght` axis.
TextStyle fredoka(double size, {double weight = 500, Color color = _ink}) =>
    TextStyle(
      fontFamily: 'Fredoka',
      fontSize: size,
      color: color,
      fontWeight: FontWeight.values[((weight ~/ 100) - 1).clamp(0, 8)],
      fontVariations: [FontVariation('wght', weight)],
      height: 1.15,
    );

class StartOverlay extends StatelessWidget {
  const StartOverlay({super.key, required this.game});
  final KafilaGame game;

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(child: _startMenu()),
      const Positioned(left: 0, right: 0, bottom: 0, child: _MenuBanner()),
    ]);
  }

  Widget _startMenu() {
    return _Scrim(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Image.asset('assets/icon/icon.png', width: 88, height: 88),
          ),
          const SizedBox(height: 16),
          Text(appName.toUpperCase(), style: fredoka(44, weight: 700)),
          const SizedBox(height: 6),
          Text('Dodge the line. Keep the march going.',
              textAlign: TextAlign.center, style: fredoka(17, weight: 400, color: _muted)),
          if (game.best > 0) ...[
            const SizedBox(height: 10),
            Text('Best  ${game.best}', style: fredoka(16, weight: 600, color: _orange)),
          ],
          const SizedBox(height: 18),
          const StreakStrip(),
          const SizedBox(height: 18),
          const _HowToCard(),
          const SizedBox(height: 26),
          _PlayButton(label: 'START', onTap: game.startGame),
          const SizedBox(height: 6),
          const MenuLinks(),
          const _GamesButtons(),
        ],
      ),
    );
  }
}

class GameOverOverlay extends StatefulWidget {
  const GameOverOverlay({super.key, required this.game});
  final KafilaGame game;

  @override
  State<GameOverOverlay> createState() => _GameOverOverlayState();
}

class _GameOverOverlayState extends State<GameOverOverlay> {
  /// The restart button stays inert for a second so a panicked tap at the
  /// moment of death can't land on a freshly shown ad or skip the screen.
  bool _restartReady = false;

  KafilaGame get game => widget.game;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 1), () {
      if (mounted) setState(() => _restartReady = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return _Scrim(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('MARCH STOPPED', style: fredoka(34, weight: 700)),
          const SizedBox(height: 20),
          Text('${game.score.floor()}', style: fredoka(72, weight: 700, color: _orange)),
          Text('metres marched', style: fredoka(16, color: _muted)),
          const SizedBox(height: 14),
          if (game.newBest)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: _teal.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _teal),
              ),
              child: Text('NEW BEST!', style: fredoka(15, weight: 600, color: _teal)),
            )
          else
            Text('Best  ${game.best}', style: fredoka(18, color: _muted)),
          const SizedBox(height: 30),
          if (game.canContinue) ...[
            _PlayButton(
              label: 'CONTINUE  ▶ AD',
              color: _teal,
              onTap: game.continueRun,
            ),
            const SizedBox(height: 14),
          ],
          _PlayButton(
            label: 'RUN AGAIN',
            onTap: _restartReady ? game.restartFromGameOver : null,
          ),
          const _GamesButtons(),
        ],
      ),
    );
  }
}

class HudOverlay extends StatelessWidget {
  const HudOverlay({super.key, required this.game});
  final KafilaGame game;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Align(
          alignment: Alignment.topCenter,
          child: _ScoreTicker(game: game),
        ),
      ),
    );
  }
}

/// Rebuilds every frame while running to show the live score without
/// coupling to Flame's render.
class _ScoreTicker extends StatefulWidget {
  const _ScoreTicker({required this.game});
  final KafilaGame game;
  @override
  State<_ScoreTicker> createState() => _ScoreTickerState();
}

class _ScoreTickerState extends State<_ScoreTicker> {
  @override
  Widget build(BuildContext context) {
    if (widget.game.running) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${widget.game.score.floor()}',
              style: fredoka(30, weight: 700).copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()])),
          if (widget.game.best > 0) ...[
            const SizedBox(width: 12),
            Text('BEST ${widget.game.best}', style: fredoka(13, weight: 500, color: _muted)),
          ],
        ],
      ),
    );
  }
}

class _HowToCard extends StatelessWidget {
  const _HowToCard();
  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: const Column(
        children: [
          _HowRow(icon: Icons.swap_horiz_rounded, text: 'Swipe or tap the sides to change lane'),
          SizedBox(height: 10),
          _HowRow(icon: Icons.keyboard_double_arrow_up_rounded, text: 'Swipe up or tap the middle to hop barricades'),
          SizedBox(height: 10),
          _HowRow(icon: Icons.shield_outlined, text: 'Officers can\'t be hopped. Dodge them'),
        ],
      ),
    );
  }
}

class _HowRow extends StatelessWidget {
  const _HowRow({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: _orange, size: 26),
        const SizedBox(width: 14),
        Expanded(child: Text(text, style: fredoka(15, weight: 400))),
      ],
    );
  }
}

/// Darkens the live street behind a menu, keeping the scene visible.
class _Scrim extends StatelessWidget {
  const _Scrim({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xE615181B), Color(0xB315181B), Color(0x3315181B)],
          stops: [0, 0.55, 0.8],
        ),
      ),
      alignment: const Alignment(0, -0.62),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: child,
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.label, required this.onTap, this.color = _orange});
  final String label;
  final VoidCallback? onTap;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      height: 62,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          elevation: 6,
          shadowColor: color.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(31)),
        ),
        child: Text(label, style: fredoka(24, weight: 700, color: Colors.white)),
      ),
    );
  }
}

/// Leaderboard and achievements shortcuts; hidden until Play Games is set up.
class _GamesButtons extends StatelessWidget {
  const _GamesButtons();

  @override
  Widget build(BuildContext context) {
    if (!PlayGamesIds.configured) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: PlayGames.instance.showLeaderboard,
            child: Text('LEADERBOARD', style: fredoka(14, weight: 600, color: _teal)),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: PlayGames.instance.showAchievements,
            child: Text('ACHIEVEMENTS', style: fredoka(14, weight: 600, color: _teal)),
          ),
        ],
      ),
    );
  }
}

/// Adaptive banner shown on the main menu only; mounted solely by StartOverlay,
/// so it is disposed the moment a run starts and never appears in play.
class _MenuBanner extends StatefulWidget {
  const _MenuBanner();
  @override
  State<_MenuBanner> createState() => _MenuBannerState();
}

class _MenuBannerState extends State<_MenuBanner> {
  BannerAd? _ad;
  bool _requested = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_requested || Premium.instance.owned) return;
    _requested = true;
    final width = MediaQuery.sizeOf(context).width.truncate();
    Ads.instance.loadBanner(width).then((ad) {
      if (!mounted || Premium.instance.owned) {
        ad?.dispose();
      } else if (ad != null) {
        setState(() => _ad = ad);
      }
    });
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Premium.instance,
      builder: (context, _) {
        final ad = _ad;
        if (ad == null || Premium.instance.owned) return const SizedBox.shrink();
        return SafeArea(
          top: false,
          child: SizedBox(
            width: ad.size.width.toDouble(),
            height: ad.size.height.toDouble(),
            child: AdWidget(ad: ad),
          ),
        );
      },
    );
  }
}
