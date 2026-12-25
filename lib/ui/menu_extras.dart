// ignore_for_file: deprecated_member_use -- flutter/material.dart deprecated in newest Flutter; migrate to material_ui separately
import 'package:flutter/material.dart';

import '../brand.dart';
import '../services/play_games.dart';
import '../services/play_games_ids.dart';
import '../services/player.dart';
import '../services/purchases.dart';
import '../services/streak.dart';
import 'overlays.dart' show fredoka;

const _orange = Color(0xFFEE7205);
const _teal = Color(0xFF5CC2B5);
const _ink = Color(0xFFF2EEE8);
const _muted = Color(0xFFB9BEC2);
const _night = Color(0xFF15181B);

/// Home-screen streak: count, last 7 days, longest. No guilt when it is 0.
class StreakStrip extends StatelessWidget {
  const StreakStrip({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Streak.instance,
      builder: (context, _) {
        final now = DateTime.now();
        final s = Streak.instance.state;
        final n = s.shownCurrent(now);
        final week = s.lastSeven(now);
        return Semantics(
          label: n == 0
              ? 'Daily streak. Finish a round today to start one.'
              : 'Daily streak $n days, longest ${s.longest}',
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(n == 0 ? 'Finish a round to start a streak' : '$n day streak',
                style: fredoka(20, weight: 600, color: n == 0 ? _muted : _orange)),
            const SizedBox(height: 10),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 7; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: week[i] ? _orange : Colors.transparent,
                    border: Border.all(color: week[i] ? _orange : _muted, width: 2),
                  ),
                  child: week[i]
                      ? const Icon(Icons.check_rounded, size: 16, color: _night)
                      : null,
                ),
              ],
            ]),
            if (s.longest > 0) ...[
              const SizedBox(height: 8),
              Text('Longest  ${s.longest}', style: fredoka(16, color: _muted)),
            ],
          ]),
        );
      },
    );
  }
}

/// Player name and Premium shortcuts under the start button.
class MenuLinks extends StatelessWidget {
  const MenuLinks({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Player.instance, Premium.instance]),
      builder: (context, _) {
        final name = Player.instance.name;
        return Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              onPressed: () => showPlayerSheet(context),
              icon: const Icon(Icons.person_outline_rounded, color: _teal),
              label: Text(name ?? 'Set your name',
                  style: fredoka(16, weight: 600, color: _teal)),
            ),
            if (Premium.instance.available)
              TextButton.icon(
                onPressed: () => showPremiumSheet(context),
                icon: Icon(
                    Premium.instance.owned ? Icons.check_circle_outline : Icons.block_rounded,
                    color: _teal),
                label: Text(Premium.instance.owned ? 'Premium' : 'Remove ads',
                    style: fredoka(16, weight: 600, color: _teal)),
              ),
          ],
        );
      },
    );
  }
}

Future<void> showPlayerSheet(BuildContext context) => _sheet(context, const _PlayerSheet());
Future<void> showPremiumSheet(BuildContext context) => _sheet(context, const _PremiumSheet());

Future<void> _sheet(BuildContext context, Widget child) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _night,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
            24, 24, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(child: child),
      ),
    );

class _SheetButton extends StatelessWidget {
  const _SheetButton(this.label, this.onTap);
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(
            backgroundColor: _orange,
            foregroundColor: _night,
            disabledBackgroundColor: const Color(0xFF3A3F44),
            shape: const StadiumBorder(),
          ),
          child: Text(label, style: fredoka(20, weight: 700, color: _night)),
        ),
      );
}

class _PlayerSheet extends StatefulWidget {
  const _PlayerSheet();
  @override
  State<_PlayerSheet> createState() => _PlayerSheetState();
}

class _PlayerSheetState extends State<_PlayerSheet> {
  late final _ctl = TextEditingController(text: Player.instance.name ?? '');
  String? _error;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _save() {
    Player.instance.setName(_ctl.text).then((ok) {
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop();
      } else {
        setState(() => _error = '3 to 16 letters, digits or spaces');
      }
    });
  }

  Future<void> _signIn() async {
    await PlayGames.instance.signIn();
    await Player.instance.adoptPlayGamesName(await PlayGames.instance.playerName());
    if (!mounted) return;
    setState(() => _ctl.text = Player.instance.name ?? _ctl.text);
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = PlayGames.instance.signedIn;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Your name', style: fredoka(28, weight: 700)),
      const SizedBox(height: 6),
      Text('Kept on this phone. Not sent anywhere.', style: fredoka(16, weight: 400, color: _muted)),
      const SizedBox(height: 16),
      TextField(
        controller: _ctl,
        maxLength: 16,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        style: fredoka(20, weight: 500),
        cursorColor: _orange,
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          errorText: _error,
          errorStyle: fredoka(16, color: const Color(0xFFFF8A80)),
          counterStyle: fredoka(16, color: _muted),
          enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: _muted)),
          focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: _orange, width: 2)),
        ),
      ),
      const SizedBox(height: 12),
      _SheetButton('SAVE', _save),
      if (PlayGamesIds.configured) ...[
        const SizedBox(height: 18),
        if (signedIn)
          Text('Signed in with Google Play Games', style: fredoka(16, weight: 500, color: _teal))
        else ...[
          TextButton(
            onPressed: _signIn,
            child: Text('Sign in with Google Play Games',
                style: fredoka(16, weight: 600, color: _teal)),
          ),
          Text('Optional. The game plays fully without it.',
              style: fredoka(16, weight: 400, color: _muted)),
        ],
      ],
    ]);
  }
}

class _PremiumSheet extends StatelessWidget {
  const _PremiumSheet();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Premium.instance,
      builder: (context, _) {
        final p = Premium.instance;
        final price = p.price;
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$appName Premium', style: fredoka(28, weight: 700)),
          const SizedBox(height: 14),
          for (final t in const [
            'No banner ad on the menu',
            'No full-screen ad between runs',
          ])
            _Line(Icons.check_rounded, t, _teal),
          const SizedBox(height: 6),
          Text(
            'The Continue button still offers an ad you choose to watch. '
            'Premium adds nothing else to the game: no extra speed, lives or score.',
            style: fredoka(16, weight: 400, color: _muted),
          ),
          const SizedBox(height: 10),
          Text('One payment. Not a subscription. Kept with your Google account.',
              style: fredoka(16, weight: 400, color: _muted)),
          const SizedBox(height: 18),
          if (p.owned)
            Text('Premium is on. Thank you.', style: fredoka(20, weight: 600, color: _teal))
          else
            _SheetButton(
              p.pending
                  ? 'WAITING FOR PAYMENT'
                  : (price == null ? 'PRICE UNAVAILABLE' : 'REMOVE ADS  $price'),
              (price == null || p.busy || p.pending) ? null : p.buy,
            ),
          if (p.message != null) ...[
            const SizedBox(height: 10),
            Text(p.message!, style: fredoka(16, weight: 400, color: _ink)),
          ],
          Center(
            child: TextButton(
              onPressed: p.restore,
              child: Text('Restore purchase', style: fredoka(16, weight: 600, color: _teal)),
            ),
          ),
        ]);
      },
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text, this.color);
  final IconData icon;
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: fredoka(18, weight: 500))),
        ]),
      );
}
