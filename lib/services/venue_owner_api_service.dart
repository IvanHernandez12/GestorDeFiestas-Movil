/*
 * @empresa Bigbitbyte
 * @descripción Cliente REST para el apartado móvil de Dueño de Salón (eventos, entregas/QR y plano 2D).
 */

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/venue_owner_models.dart';
import 'api_service.dart';

class VenueOwnerApiService {
  VenueOwnerApiService({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = _normalizeBaseUrl(baseUrl ?? ApiService.defaultBaseUrl);

  final http.Client _client;
  final String _baseUrl;

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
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

  Future<VenueEventsResponse> fetchEvents(String token) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/venue/events'),
      headers: _authHeaders(token),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      return VenueEventsResponse.fromJson(body);
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudieron cargar los eventos de tu salón.',
    );
  }

  Future<VenueEventDetail> fetchEventDetail(String token, int eventId) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/venue/events/$eventId'),
      headers: _authHeaders(token),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      return VenueEventDetail.fromJson(body);
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudo cargar el detalle del evento.',
    );
  }

  Future<VenueQrScanResult> scanProviderQr(
    String token,
    int eventId,
    String qrToken,
  ) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/venue/events/$eventId/scan-provider-qr'),
      headers: _authHeaders(token, includeJsonContentType: true),
      body: jsonEncode(<String, String>{'qr_token': qrToken.trim()}),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      return VenueQrScanResult.fromJson(body);
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudo validar el QR del proveedor.',
    );
  }

  Map<String, dynamic>? _decodeJsonMap(String raw) {
    if (raw.trim().isEmpty) {
      return null;
    }

    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw const ApiException('El servidor devolvió una respuesta inválida.');
    }
    return decoded is Map<String, dynamic> ? decoded : null;
  }

  ApiException _buildError(
    int statusCode,
    Map<String, dynamic>? body,
    String fallback,
  ) {
    if (statusCode == 401) {
      return ApiException(
        _extractMessage(body) ?? 'Tu sesión expiró. Inicia sesión de nuevo.',
        statusCode: 401,
      );
    }

    final errors = body?['errors'];
    if (errors is Map<String, dynamic>) {
      final qrErrors = errors['qr_token'];
      if (qrErrors is List && qrErrors.isNotEmpty) {
        final first = qrErrors.first?.toString().trim();
        if (first != null && first.isNotEmpty) {
          return ApiException(first, statusCode: statusCode);
        }
      }
      for (final value in errors.values) {
        if (value is List && value.isNotEmpty) {
          final first = value.first?.toString().trim();
          if (first != null && first.isNotEmpty) {
            return ApiException(first, statusCode: statusCode);
          }
        }
      }
    }

    return ApiException(
      _extractMessage(body) ?? fallback,
      statusCode: statusCode,
    );
  }

  String? _extractMessage(Map<String, dynamic>? body) {
    final msg = body?['message']?.toString().trim();
    return (msg != null && msg.isNotEmpty) ? msg : null;
  }

  void dispose() {
    _client.close();
  }
}
