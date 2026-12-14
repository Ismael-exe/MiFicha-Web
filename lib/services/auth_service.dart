import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/api_config.dart';

class WebAuthResult {
  const WebAuthResult({
    required this.success,
    required this.message,
    this.role,
  });

  final bool success;
  final String message;
  final String? role;
}

typedef AuthResult = WebAuthResult;

class AuthService {
  AuthService._();

  static String? accessToken;
  static String? currentRole;
  static String? currentEmail;

  static Map<String, String> authHeaders() {
    return ApiConfig.jsonHeaders(token: accessToken);
  }

  static void logout() {
    accessToken = null;
    currentRole = null;
    currentEmail = null;
  }

  static String? _extractRoleFromJwt(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final normalized = base64Url.normalize(parts[1]);
      final payloadJson = utf8.decode(base64Url.decode(normalized));
      final decoded = jsonDecode(payloadJson);
      if (decoded is Map<String, dynamic>) {
        return decoded['role']?.toString() ?? decoded['rol']?.toString();
      }
    } catch (_) {}
    return null;
  }

  static Future<WebAuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      final cleanEmail = email.trim();
      final response = await http
          .post(
            Uri.parse(ApiConfig.loginEndpoint),
            headers: ApiConfig.jsonHeaders(),
            body: jsonEncode({
              'email': cleanEmail,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 12));

      final dynamic decoded = response.body.isNotEmpty
          ? jsonDecode(utf8.decode(response.bodyBytes))
          : null;
      final Map<String, dynamic> data =
          decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final token = data['access_token']?.toString() ??
            data['token']?.toString() ??
            '';
        if (token.isEmpty) {
          return const WebAuthResult(
            success: false,
            message: 'El servidor no devolvió un access_token válido.',
          );
        }

        final role = data['role']?.toString() ??
            (data['user'] is Map<String, dynamic>
                ? data['user']['role']?.toString()
                : null) ??
            _extractRoleFromJwt(token);

        if (role?.trim().toLowerCase() == 'patient') {
          return const WebAuthResult(
            success: false,
            message:
                'Acceso denegado: este panel es solo para administración y médicos.',
          );
        }

        accessToken = token;
        currentRole = role;
        currentEmail = cleanEmail;

        return WebAuthResult(
          success: true,
          message: 'Sesión iniciada correctamente.',
          role: currentRole,
        );
      }

      return WebAuthResult(
        success: false,
        message: _extractError(decoded, 'Credenciales inválidas.'),
      );
    } catch (_) {
      return const WebAuthResult(
        success: false,
        message:
            'No se pudo conectar con el servidor. Verifica que FastAPI esté activo y CORS habilitado.',
      );
    }
  }

  static String _extractError(dynamic body, String fallback) {
    if (body is Map<String, dynamic>) {
      final detail = body['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map<String, dynamic> && first['msg'] != null) {
          return first['msg'].toString();
        }
      }
      if (body['message'] is String && body['message'].toString().isNotEmpty) {
        return body['message'].toString();
      }
    }
    return fallback;
  }
}