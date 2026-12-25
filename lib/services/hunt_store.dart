import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/hunt.dart';

/// Enregistre la chasse sur le téléphone : elle survit à la fermeture de
/// l'application. Rien n'est envoyé ailleurs.
class HuntStore {
  static const _key = 'hunt';
  final _preferences = SharedPreferencesAsync();

  Future<Hunt> load() async {
    final text = await _preferences.getString(_key);
    if (text == null) return Hunt.empty;
    try {
      return Hunt.fromJson(jsonDecode(text));
    } on FormatException {
      return Hunt.empty;
    }
  }

  Future<void> save(Hunt hunt) => hunt.phase == HuntPhase.none
      ? _preferences.remove(_key)
      : _preferences.setString(_key, jsonEncode(hunt.toJson()));
}
