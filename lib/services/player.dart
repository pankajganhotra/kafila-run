import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The player's name, kept on the phone only. Never sent anywhere.
class Player extends ChangeNotifier {
  static final Player instance = Player();
  static const _key = 'player_name';

  String? name;
  SharedPreferences? _prefs;

  static final _allowed = RegExp(r'^[\p{L}\p{N} ]{3,16}$', unicode: true);

  /// Trimmed, single-spaced name if valid (3-16 letters, digits, space), else null.
  static String? clean(String raw) {
    final s = raw.trim().replaceAll(RegExp(r' +'), ' ');
    return _allowed.hasMatch(s) ? s : null;
  }

  /// Best-effort name from Play Games: drops unsupported characters, cuts to 16.
  static String? fromPlayGames(String? raw) {
    if (raw == null) return null;
    final s = raw.replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), '');
    final t = s.trim().replaceAll(RegExp(r' +'), ' ');
    return clean(t.length > 16 ? t.substring(0, 16) : t);
  }

  Future<void> load([SharedPreferences? prefs]) async {
    try {
      _prefs = prefs ?? await SharedPreferences.getInstance();
      name = _prefs!.getString(_key);
      notifyListeners();
    } catch (_) {}
  }

  /// Returns false when [raw] is not a valid name.
  Future<bool> setName(String raw) async {
    final n = clean(raw);
    if (n == null) return false;
    name = n;
    notifyListeners();
    await _prefs?.setString(_key, n);
    return true;
  }

  /// Starts a name from Play Games, only while the player has none of their own.
  Future<void> adoptPlayGamesName(String? raw) async {
    if (name != null) return;
    final n = fromPlayGames(raw);
    if (n != null) await setName(n);
  }
}
