import 'dart:convert';

import 'package:http/http.dart' as http;

// Ajusta esta ruta según dónde tengas api_config.dart dentro de lib/core/
import '../core/api_config.dart';

class AuthService {
  AuthService._();

  static String? accessToken;

  static Map<String, String> authHeaders() {
    return ApiConfig.jsonHeaders(token: accessToken);
  }

  static Future<bool> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse(ApiConfig.loginEndpoint),
            headers: ApiConfig.jsonHeaders(),
            body: jsonEncode({
              'email': email.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return false;
      }

      if (response.body.isEmpty) return false;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) return false;

      final token = decoded['access_token']?.toString();
      if (token == null || token.isEmpty) return false;

      accessToken = token;
      return true;
    } catch (_) {
      return false;
    }
  }
}