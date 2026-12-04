/*
 * @empresa Bigbitbyte
 * @autor Ivan Hernandez Hinojosa
 * @creado 24/noviembre/2026
 * @modificado 24/noviembre/2026
 * @descripción Consulta el endpoint público de invitaciones mediante el token QR.
 */

import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  static const String _baseUrl = 'http://192.168.1.7:8081/api';
  final http.Client _client;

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

    Object? decodedBody;
    try {
      decodedBody = jsonDecode(response.body);
    } on FormatException {
      throw const ApiException('El servidor devolvió una respuesta inválida.');
    }

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decodedBody is Map<String, dynamic>) {
      return decodedBody;
    }

    final message = decodedBody is Map<String, dynamic>
        ? decodedBody['message'] as String?
        : null;
    throw ApiException(
      message ?? 'Invitación no encontrada.',
      statusCode: response.statusCode,
    );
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

    Object? decodedBody;
    try {
      decodedBody = jsonDecode(response.body);
    } on FormatException {
      throw const ApiException('El servidor devolvió una respuesta inválida.');
    }

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decodedBody is Map<String, dynamic>) {
      return decodedBody;
    }

    final message = decodedBody is Map<String, dynamic>
        ? decodedBody['message'] as String?
        : null;
    throw ApiException(
      message ?? 'No se encontró la invitación grupal.',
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

    Object? decodedBody;
    try {
      decodedBody = jsonDecode(response.body);
    } on FormatException {
      throw const ApiException('El servidor devolvió una respuesta inválida.');
    }

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decodedBody is Map<String, dynamic>) {
      return decodedBody;
    }

    final message = decodedBody is Map<String, dynamic>
        ? decodedBody['message'] as String?
        : null;
    throw ApiException(
      message ?? 'No se pudo registrar el invitado.',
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

    Object? decodedBody;
    try {
      decodedBody = jsonDecode(response.body);
    } on FormatException {
      throw const ApiException('El servidor devolvió una respuesta inválida.');
    }

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decodedBody is Map<String, dynamic>) {
      return decodedBody;
    }

    final message = decodedBody is Map<String, dynamic>
        ? decodedBody['message'] as String?
        : null;
    throw ApiException(
      message ?? 'No se pudo registrar tu respuesta.',
      statusCode: response.statusCode,
    );
  }

  void dispose() {
    _client.close();
  }
}

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
