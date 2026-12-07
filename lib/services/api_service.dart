/*
 * @empresa Bigbitbyte
 * @autor Ivan Hernandez Hinojosa
 * @creado 24/noviembre/2026
 * @modificado 06/diciembre/2026
 * @descripción Consulta los endpoints públicos de invitaciones, registro, carga de fotos y álbum.
 */

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/guest_invitation_models.dart';

class ApiService {
  ApiService({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = _normalizeBaseUrl(baseUrl ?? defaultBaseUrl);

  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.1.7:8081/api',
  );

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

  /// Resuelve la URL de una fotografía evitando duplicar `/api` si el backend
  /// devuelve rutas relativas iniciadas con `/api/...`.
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

  Future<Map<String, dynamic>> getGuestByQrToken(String qrToken) async {
    final token = qrToken.trim();
    if (token.isEmpty) {
      throw const ApiException('Ingresa el token de tu invitación.');
    }

    final encodedToken = Uri.encodeComponent(token);
    final response = await _client.get(
      Uri.parse('$_baseUrl/public/guest/$encodedToken'),
      headers: const {'Accept': 'application/json'},
    );

    final decodedBody = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decodedBody != null) {
      return decodedBody;
    }

    throw ApiException(
      _extractErrorMessage(decodedBody, 'Invitación no encontrada.'),
      statusCode: response.statusCode,
    );
  }

  Future<GuestInvitationPass> getGuestPass(String qrToken) async {
    final data = await getGuestByQrToken(qrToken);
    return GuestInvitationPass.fromJson(data);
  }

  Future<Map<String, dynamic>> getCategoryByToken(String token) async {
    final publicToken = token.trim();
    if (publicToken.isEmpty) {
      throw const ApiException('Ingresa el token de la invitación grupal.');
    }

    final response = await _client.get(
      Uri.parse(
        '$_baseUrl/public/category/${Uri.encodeComponent(publicToken)}',
      ),
      headers: const {'Accept': 'application/json'},
    );

    final decodedBody = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decodedBody != null) {
      return decodedBody;
    }

    throw ApiException(
      _extractErrorMessage(decodedBody, 'No se encontró la invitación grupal.'),
      statusCode: response.statusCode,
    );
  }

  Future<Map<String, dynamic>> registerGuestInCategory(
    String token,
    String name,
    String email,
  ) async {
    final publicToken = token.trim();
    if (publicToken.isEmpty) {
      throw const ApiException('No se encontró el token de la categoría.');
    }

    final response = await _client.post(
      Uri.parse(
        '$_baseUrl/public/category/${Uri.encodeComponent(publicToken)}/register',
      ),
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'name': name.trim(),
        'email': email.trim().isEmpty ? null : email.trim(),
      }),
    );

    final decodedBody = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decodedBody != null) {
      return decodedBody;
    }

    throw ApiException(
      _extractErrorMessage(decodedBody, 'No se pudo registrar el invitado.'),
      statusCode: response.statusCode,
    );
  }

  Future<Map<String, dynamic>> updateGuestStatus(
    String qrToken,
    String status,
  ) async {
    final token = qrToken.trim();
    if (token.isEmpty) {
      throw const ApiException('No se encontró el token de tu invitación.');
    }

    final response = await _client.patch(
      Uri.parse('$_baseUrl/public/guest/${Uri.encodeComponent(token)}/status'),
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'status': status}),
    );

    final decodedBody = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decodedBody != null) {
      return decodedBody;
    }

    throw ApiException(
      _extractErrorMessage(decodedBody, 'No se pudo registrar tu respuesta.'),
      statusCode: response.statusCode,
    );
  }

  Future<PhotoUploadResult> uploadGuestPhoto(
    String qrToken,
    File compressedImage,
  ) async {
    final token = qrToken.trim();
    if (token.isEmpty) {
      throw const ApiException('No se encontró el token de tu invitación.');
    }
    if (!await compressedImage.exists()) {
      throw const ApiException('No se encontró la fotografía a enviar.');
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$_baseUrl/public/guest/${Uri.encodeComponent(token)}/photos'),
    );
    request.headers['Accept'] = 'application/json';
    request.files.add(
      await http.MultipartFile.fromPath('photo', compressedImage.path),
    );

    final streamedResponse = await _client.send(request);
    final response = await http.Response.fromStream(streamedResponse);
    final decodedBody = _decodeJsonMap(response.body);

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decodedBody != null) {
      return PhotoUploadResult.fromJson(decodedBody);
    }

    if (response.statusCode == 429) {
      final retryAfter =
          _parseInt(decodedBody?['retry_after_seconds']) ??
          _parseInt(response.headers['retry-after']);
      throw ApiException(
        _extractErrorMessage(
          decodedBody,
          retryAfter != null
              ? 'Debes esperar $retryAfter segundos antes de subir otra fotografía.'
              : 'Debes esperar antes de subir otra fotografía.',
        ),
        statusCode: 429,
        retryAfterSeconds: retryAfter,
      );
    }

    if (response.statusCode == 403) {
      throw ApiException(
        _extractErrorMessage(
          decodedBody,
          'Tu acceso a la cámara se habilita cuando escanean tu QR en la entrada.',
        ),
        statusCode: 403,
      );
    }

    if (response.statusCode == 422) {
      throw ApiException(
        _extractValidationMessage(
          decodedBody,
          'La fotografía no cumple con los requisitos o alcanzaste tu límite.',
        ),
        statusCode: 422,
      );
    }

    throw ApiException(
      _extractErrorMessage(decodedBody, 'No se pudo subir la fotografía.'),
      statusCode: response.statusCode,
    );
  }

  Future<List<EventPhotoItem>> fetchGuestAlbum(String qrToken) async {
    final token = qrToken.trim();
    if (token.isEmpty) {
      throw const ApiException('No se encontró el token de tu invitación.');
    }

    final response = await _client.get(
      Uri.parse('$_baseUrl/public/guest/${Uri.encodeComponent(token)}/photos'),
      headers: const {'Accept': 'application/json'},
    );

    final decodedBody = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decodedBody != null) {
      final rawPhotos = decodedBody['photos'];
      if (rawPhotos is! List) {
        return const <EventPhotoItem>[];
      }
      return rawPhotos
          .whereType<Map<String, dynamic>>()
          .map(EventPhotoItem.fromJson)
          .where((photo) => photo.url.isNotEmpty)
          .toList(growable: false);
    }

    if (response.statusCode == 403) {
      throw ApiException(
        _extractErrorMessage(
          decodedBody,
          'El álbum de fotografías aún no está disponible.',
        ),
        statusCode: 403,
      );
    }

    throw ApiException(
      _extractErrorMessage(decodedBody, 'No se pudo cargar el álbum.'),
      statusCode: response.statusCode,
    );
  }

  Map<String, dynamic>? _decodeJsonMap(String body) {
    if (body.trim().isEmpty) {
      return null;
    }

    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const ApiException('El servidor devolvió una respuesta inválida.');
    }

    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return null;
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
      final photoErrors = errors['photo'];
      if (photoErrors is List && photoErrors.isNotEmpty) {
        final first = photoErrors.first?.toString().trim();
        if (first != null && first.isNotEmpty) {
          return first;
        }
      }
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

  int? _parseInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value.trim());
    }
    return null;
  }

  void dispose() {
    _client.close();
  }
}

class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.retryAfterSeconds,
  });

  final String message;
  final int? statusCode;
  final int? retryAfterSeconds;

  @override
  String toString() => message;
}
