/*
 * @empresa Bigbitbyte
 * @descripción Cliente HTTP REST para autenticación, eventos, check-in QR y álbum del organizador.
 */

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/organizer_models.dart';
import 'api_service.dart';

class OrganizerApiService {
  OrganizerApiService({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = _normalizeBaseUrl(baseUrl ?? ApiService.defaultBaseUrl);

  final http.Client _client;
  final String _baseUrl;

  String get baseUrl => _baseUrl;

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Resuelve `$baseUrl` + `api_url` evitando duplicar `/api` si ya está presente.
  String resolvePhotoUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }

    final baseUri = Uri.parse(_baseUrl);
    if (trimmed.startsWith('/api/') || trimmed == '/api') {
      return baseUri.resolve(trimmed).toString();
    }
    if (trimmed.startsWith('/')) {
      return '$_baseUrl$trimmed';
    }
    return '$_baseUrl/$trimmed';
  }

  Map<String, String> _authHeaders(
    String token, {
    bool includeJsonContentType = false,
  }) {
    return <String, String>{
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
      if (includeJsonContentType) 'Content-Type': 'application/json',
    };
  }

  Future<OrganizerAuthSession> login({
    required String email,
    required String password,
  }) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/auth/login'),
      headers: const <String, String>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(<String, String>{
        'email': email.trim(),
        'password': password,
      }),
    );

    final decoded = _decodeJson(response.body);
    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decoded is Map<String, dynamic>) {
      final session = OrganizerAuthSession.fromJson(decoded);
      if (session.token.isEmpty) {
        throw const ApiException('El servidor no devolvió un token válido.');
      }
      return session;
    }

    final bodyMap = decoded is Map<String, dynamic> ? decoded : null;
    if (response.statusCode == 401) {
      throw ApiException(
        _extractErrorMessage(bodyMap, 'Credenciales inválidas.'),
        statusCode: 401,
      );
    }
    if (response.statusCode == 403) {
      throw ApiException(
        _extractErrorMessage(bodyMap, 'Tu cuenta está desactivada.'),
        statusCode: 403,
      );
    }
    if (response.statusCode == 422) {
      throw ApiException(
        _extractValidationMessage(
          bodyMap,
          'Revisa el correo y la contraseña ingresados.',
        ),
        statusCode: 422,
      );
    }

    throw ApiException(
      _extractErrorMessage(bodyMap, 'No fue posible iniciar sesión.'),
      statusCode: response.statusCode,
    );
  }

  Future<void> logout(String token) async {
    if (token.trim().isEmpty) {
      return;
    }

    final response = await _client.post(
      Uri.parse('$_baseUrl/auth/logout'),
      headers: _authHeaders(token),
    );

    if (response.statusCode == 401 ||
        (response.statusCode >= 200 && response.statusCode < 300)) {
      return;
    }

    final decoded = _decodeJson(response.body);
    final bodyMap = decoded is Map<String, dynamic> ? decoded : null;
    throw ApiException(
      _extractErrorMessage(bodyMap, 'No se pudo cerrar la sesión.'),
      statusCode: response.statusCode,
    );
  }

  Future<List<OrganizerEvent>> fetchEvents(String token) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/events'),
      headers: _authHeaders(token),
    );

    final decoded = _decodeJson(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final rawList = _extractList(decoded, preferredKeys: const ['events', 'data']);
      return rawList
          .whereType<Map<String, dynamic>>()
          .map(OrganizerEvent.fromJson)
          .toList(growable: false);
    }

    final bodyMap = decoded is Map<String, dynamic> ? decoded : null;
    throw ApiException(
      _extractErrorMessage(
        bodyMap,
        response.statusCode == 401
            ? 'Tu sesión expiró. Inicia sesión de nuevo.'
            : 'No se pudieron cargar los eventos.',
      ),
      statusCode: response.statusCode,
    );
  }

  Future<List<OrganizerGuest>> fetchEventGuests(
    String token,
    int eventId,
  ) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/events/$eventId/guests'),
      headers: _authHeaders(token),
    );

    final decoded = _decodeJson(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final rawList = _extractList(decoded, preferredKeys: const ['guests', 'data']);
      return rawList
          .whereType<Map<String, dynamic>>()
          .map(OrganizerGuest.fromJson)
          .toList(growable: false);
    }

    final bodyMap = decoded is Map<String, dynamic> ? decoded : null;
    throw ApiException(
      _extractErrorMessage(bodyMap, 'No se pudo cargar la lista de invitados.'),
      statusCode: response.statusCode,
    );
  }

  Future<CheckInQrResult> checkInQr(
    String token,
    int eventId,
    String qrToken,
  ) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/events/$eventId/check-in-qr'),
      headers: _authHeaders(token, includeJsonContentType: true),
      body: jsonEncode(<String, String>{'qr_token': qrToken.trim()}),
    );

    final decoded = _decodeJson(response.body);
    final bodyMap = decoded is Map<String, dynamic> ? decoded : null;

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        bodyMap != null) {
      return CheckInQrResult.fromJson(bodyMap);
    }

    if (response.statusCode == 404) {
      throw ApiException(
        _extractErrorMessage(
          bodyMap,
          'Este código QR no pertenece a este evento.',
        ),
        statusCode: 404,
      );
    }

    if (response.statusCode == 422) {
      throw ApiException(
        _extractValidationMessage(
          bodyMap,
          'El invitado rechazó la invitación.',
        ),
        statusCode: 422,
      );
    }

    if (response.statusCode == 403) {
      throw ApiException(
        _extractErrorMessage(
          bodyMap,
          'El escaneo QR no está disponible fuera de la fecha del evento.',
        ),
        statusCode: 403,
      );
    }

    throw ApiException(
      _extractErrorMessage(bodyMap, 'No se pudo registrar el check-in.'),
      statusCode: response.statusCode,
    );
  }

  Future<OrganizerAlbumResponse> fetchEventPhotos(
    String token,
    int eventId,
  ) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/events/$eventId/photos'),
      headers: _authHeaders(token),
    );

    final decoded = _decodeJson(response.body);
    final bodyMap = decoded is Map<String, dynamic> ? decoded : null;

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        bodyMap != null) {
      return OrganizerAlbumResponse.fromJson(bodyMap);
    }

    throw ApiException(
      _extractErrorMessage(
        bodyMap,
        'No se pudieron cargar las fotografías del evento.',
      ),
      statusCode: response.statusCode,
    );
  }

  Object? _decodeJson(String body) {
    if (body.trim().isEmpty) {
      return null;
    }

    try {
      return jsonDecode(body);
    } on FormatException {
      throw const ApiException('El servidor devolvió una respuesta inválida.');
    }
  }

  List<Object?> _extractList(
    Object? decoded, {
    required List<String> preferredKeys,
  }) {
    if (decoded is List) {
      return decoded;
    }
    if (decoded is Map<String, dynamic>) {
      for (final key in preferredKeys) {
        final candidate = decoded[key];
        if (candidate is List) {
          return candidate;
        }
      }
    }
    return const <Object?>[];
  }

  String _extractErrorMessage(Map<String, dynamic>? body, String fallback) {
    final message = body?['message']?.toString().trim();
    if (message != null && message.isNotEmpty) {
      return message;
    }
    return fallback;
  }

  String _extractValidationMessage(Map<String, dynamic>? body, String fallback) {
    final errors = body?['errors'];
    if (errors is Map<String, dynamic>) {
      for (final value in errors.values) {
        if (value is List && value.isNotEmpty) {
          final first = value.first?.toString().trim();
          if (first != null && first.isNotEmpty) {
            return first;
          }
        }
      }
    }
    return _extractErrorMessage(body, fallback);
  }

  void dispose() {
    _client.close();
  }
}
