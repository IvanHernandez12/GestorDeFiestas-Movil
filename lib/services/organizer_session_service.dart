/*
 * @empresa Bigbitbyte
 * @descripción Persiste y recupera localmente la sesión Bearer del organizador.
 */

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/organizer_models.dart';

class OrganizerSessionService {
  OrganizerSessionService({
    Future<SharedPreferences> Function()? preferencesProvider,
  }) : _preferencesProvider =
           preferencesProvider ?? SharedPreferences.getInstance;

  static const String _sessionKey = 'organizer_auth_session';

  final Future<SharedPreferences> Function() _preferencesProvider;

  Future<OrganizerAuthSession?> loadSession() async {
    final prefs = await _preferencesProvider();
    final raw = prefs.getString(_sessionKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final session = OrganizerAuthSession.fromJson(decoded);
      if (session.token.isEmpty) {
        return null;
      }
      return session;
    } on FormatException {
      return null;
    }
  }

  Future<void> saveSession(OrganizerAuthSession session) async {
    final prefs = await _preferencesProvider();
    await prefs.setString(_sessionKey, jsonEncode(session.toJson()));
  }

  Future<void> clearSession() async {
    final prefs = await _preferencesProvider();
    await prefs.remove(_sessionKey);
  }
}
