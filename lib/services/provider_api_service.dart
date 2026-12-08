/*
 * @empresa Bigbitbyte
 * @descripción Cliente REST para el apartado móvil de Proveedor (bookings, chat, entregas/QR y servicios).
 */

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/provider_models.dart';
import 'api_service.dart';

class ProviderApiService {
  ProviderApiService({http.Client? client, String? baseUrl})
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

  Future<ProviderProfile> fetchProfile(String token) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/provider/profile'),
      headers: _authHeaders(token),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      final rawServices = body['services'];
      final services = rawServices is List
          ? rawServices
              .whereType<Map<String, dynamic>>()
              .map(ProviderServiceItem.fromJson)
              .toList(growable: false)
          : null;
      return ProviderProfile.fromJson(
        _asMap(body['provider']),
        overrideServices: services,
      );
    }

    throw _buildError(response.statusCode, body, 'No se pudo cargar tu perfil.');
  }

  Future<ProviderProfile> updateProfile(
    String token, {
    required String businessName,
    required String category,
    required double price,
    required int capacity,
    String? contactInfo,
    String? description,
    bool isListed = true,
  }) async {
    final response = await _client.patch(
      Uri.parse('$_baseUrl/provider/profile'),
      headers: _authHeaders(token, includeJsonContentType: true),
      body: jsonEncode(<String, dynamic>{
        'business_name': businessName.trim(),
        'category': category.trim(),
        'price': price,
        'capacity': capacity,
        'contact_info': _nullIfEmpty(contactInfo),
        'description': _nullIfEmpty(description),
        'is_listed': isListed,
      }),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      return ProviderProfile.fromJson(_asMap(body['provider']));
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudo actualizar la ficha comercial.',
    );
  }

  Future<List<ProviderServiceItem>> fetchServices(String token) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/provider/services'),
      headers: _authHeaders(token),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      final raw = body['services'];
      if (raw is! List) {
        return const <ProviderServiceItem>[];
      }
      return raw
          .whereType<Map<String, dynamic>>()
          .map(ProviderServiceItem.fromJson)
          .toList(growable: false);
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudieron cargar tus servicios.',
    );
  }

  Future<ProviderServiceItem> createService(
    String token, {
    required String name,
    required String category,
    required double price,
    String? description,
    bool isActive = true,
  }) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/provider/services'),
      headers: _authHeaders(token, includeJsonContentType: true),
      body: jsonEncode(<String, dynamic>{
        'name': name.trim(),
        'category': category.trim().isEmpty ? null : category.trim(),
        'description': _nullIfEmpty(description),
        'price': price,
        'is_active': isActive,
      }),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      return ProviderServiceItem.fromJson(_asMap(body['service']));
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudo crear el servicio.',
    );
  }

  Future<ProviderServiceItem> updateService(
    String token,
    int serviceId, {
    required String name,
    required String category,
    required double price,
    String? description,
    bool isActive = true,
  }) async {
    final response = await _client.patch(
      Uri.parse('$_baseUrl/provider/services/$serviceId'),
      headers: _authHeaders(token, includeJsonContentType: true),
      body: jsonEncode(<String, dynamic>{
        'name': name.trim(),
        'category': category.trim().isEmpty ? 'Servicio' : category.trim(),
        'description': _nullIfEmpty(description),
        'price': price,
        'is_active': isActive,
      }),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      return ProviderServiceItem.fromJson(_asMap(body['service']));
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudo actualizar el servicio.',
    );
  }

  Future<void> deleteService(String token, int serviceId) async {
    final response = await _client.delete(
      Uri.parse('$_baseUrl/provider/services/$serviceId'),
      headers: _authHeaders(token),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudo eliminar el servicio.',
    );
  }

  Future<List<ProviderBooking>> fetchBookings(String token) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/provider/bookings'),
      headers: _authHeaders(token),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      final raw = body['bookings'];
      if (raw is! List) {
        return const <ProviderBooking>[];
      }
      return raw
          .whereType<Map<String, dynamic>>()
          .map(ProviderBooking.fromJson)
          .toList(growable: false);
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudieron cargar tus próximos eventos.',
    );
  }

  Future<ProviderBookingDetail> fetchBookingDetail(
    String token,
    int bookingId,
  ) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/provider/bookings/$bookingId'),
      headers: _authHeaders(token),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      return ProviderBookingDetail.fromJson(body);
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudo cargar el detalle de la contratación.',
    );
  }

  Future<ProviderBooking> addCatalogBookingItem(
    String token,
    int bookingId, {
    required int providerServiceId,
    int quantity = 1,
  }) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/provider/bookings/$bookingId/items'),
      headers: _authHeaders(token, includeJsonContentType: true),
      body: jsonEncode(<String, dynamic>{
        'provider_service_id': providerServiceId,
        'quantity': quantity,
      }),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      return ProviderBooking.fromJson(_asMap(body['booking']));
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudo agregar el paquete a la solicitud.',
    );
  }

  Future<ProviderBooking> addCustomBookingItem(
    String token,
    int bookingId, {
    required String name,
    required double unitPrice,
    int quantity = 1,
    String? description,
  }) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/provider/bookings/$bookingId/items'),
      headers: _authHeaders(token, includeJsonContentType: true),
      body: jsonEncode(<String, dynamic>{
        'name': name.trim(),
        'unit_price': unitPrice,
        'quantity': quantity,
        if (_nullIfEmpty(description) != null)
          'description': description!.trim(),
      }),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      return ProviderBooking.fromJson(_asMap(body['booking']));
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudo agregar la cotización especial.',
    );
  }

  Future<ProviderBooking> removeBookingItem(
    String token,
    int bookingId,
    int itemId,
  ) async {
    final response = await _client.delete(
      Uri.parse('$_baseUrl/provider/bookings/$bookingId/items/$itemId'),
      headers: _authHeaders(token),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      return ProviderBooking.fromJson(_asMap(body['booking']));
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudo eliminar el concepto.',
    );
  }

  Future<ProviderBooking> confirmBooking(
    String token,
    int bookingId, {
    required String deliveryDate,
    required String deliveryTime,
    String? deliveryNotes,
  }) async {
    final response = await _client.patch(
      Uri.parse('$_baseUrl/provider/bookings/$bookingId/confirm'),
      headers: _authHeaders(token, includeJsonContentType: true),
      body: jsonEncode(<String, dynamic>{
        'delivery_date': deliveryDate.trim(),
        'delivery_time': deliveryTime.trim(),
        'delivery_notes': _nullIfEmpty(deliveryNotes),
      }),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      return ProviderBooking.fromJson(_asMap(body['booking']));
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudo confirmar la entrega del paquete.',
    );
  }

  Future<List<ProviderBookingMessage>> fetchMessages(
    String token,
    int bookingId,
  ) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/provider/bookings/$bookingId/messages'),
      headers: _authHeaders(token),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      final raw = body['messages'];
      if (raw is! List) {
        return const <ProviderBookingMessage>[];
      }
      return raw
          .whereType<Map<String, dynamic>>()
          .map(ProviderBookingMessage.fromJson)
          .toList(growable: false);
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudieron cargar los mensajes del chat.',
    );
  }

  Future<ProviderBookingMessage> sendMessage(
    String token,
    int bookingId,
    String bodyText,
  ) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/provider/bookings/$bookingId/messages'),
      headers: _authHeaders(token, includeJsonContentType: true),
      body: jsonEncode(<String, String>{'body': bodyText.trim()}),
    );

    final body = _decodeJsonMap(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && body != null) {
      return ProviderBookingMessage.fromJson(_asMap(body['message']));
    }

    throw _buildError(
      response.statusCode,
      body,
      'No se pudo enviar el mensaje.',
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

    final validation = _extractValidationMessage(body);
    return ApiException(validation ?? fallback, statusCode: statusCode);
  }

  String? _extractMessage(Map<String, dynamic>? body) {
    final msg = body?['message']?.toString().trim();
    return (msg != null && msg.isNotEmpty) ? msg : null;
  }

  String? _extractValidationMessage(Map<String, dynamic>? body) {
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
    return _extractMessage(body);
  }

  Map<String, dynamic> _asMap(Object? value) {
    return value is Map<String, dynamic> ? value : <String, dynamic>{};
  }

  String? _nullIfEmpty(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  void dispose() {
    _client.close();
  }
}
