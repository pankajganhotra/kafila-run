import 'package:flutter/material.dart';

import '../game/kafila_game.dart';

const _orange = Color(0xFFE85D04);

class StartOverlay extends StatelessWidget {
  const StartOverlay({super.key, required this.game});
  final KafilaGame game;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      children: [
        const Text('✊ KAFILA RUN',
            style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: Colors.white)),
        const SizedBox(height: 10),
        const Text('Dodge the line. Keep the march going.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: Colors.white70)),
        const SizedBox(height: 22),
        const _How(),
        const SizedBox(height: 26),
        _PlayButton(label: 'START', onTap: game.startGame),
      ],
    );
  }
}

class GameOverOverlay extends StatelessWidget {
  const GameOverOverlay({super.key, required this.game});
  final KafilaGame game;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      children: [
        const Text('STOPPED 👮',
            style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Colors.white)),
        const SizedBox(height: 16),
        Text('Score  ${game.score.floor()}',
            style: const TextStyle(fontSize: 22, color: Colors.white)),
        Text('Best  ${game.best}',
            style: const TextStyle(fontSize: 16, color: Colors.white54)),
        const SizedBox(height: 26),
        _PlayButton(label: 'RUN AGAIN', onTap: game.startGame),
      ],
    );
  }
}

class HudOverlay extends StatelessWidget {
  const HudOverlay({super.key, required this.game});
  final KafilaGame game;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: _ScoreTicker(game: game),
        ),
      ),
    );
  }
}

/// Rebuilds ~30fps to show the live score without coupling to Flame's render.
class _ScoreTicker extends StatefulWidget {
  const _ScoreTicker({required this.game});
  final KafilaGame game;
  @override
  State<_ScoreTicker> createState() => _ScoreTickerState();
}

class _ScoreTickerState extends State<_ScoreTicker> {
  @override
  Widget build(BuildContext context) {
    // schedule a rebuild next frame while running
    if (widget.game.running) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text('${widget.game.score.floor()}',
          style: const TextStyle(
              fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
    );
  }
}

class _How extends StatelessWidget {
  const _How();
  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        Text('⬅️ swipe ➡️   change lane',
            style: TextStyle(color: Colors.white70, fontSize: 14)),
        SizedBox(height: 6),
        Text('⬆️ swipe up   hop over 🚧',
            style: TextStyle(color: Colors.white70, fontSize: 14)),
        SizedBox(height: 6),
        Text('👮 can’t be jumped — dodge it',
            style: TextStyle(color: Colors.white70, fontSize: 14)),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xCC1D1D1D),
      alignment: Alignment.center,
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: _orange,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
      child: Text(label),
    );
  }
}
