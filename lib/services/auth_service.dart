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

      if (response.statusCode == 401) {
        return const WebAuthResult(
          success: false,
          message: 'Credenciales inválidas.',
        );
      }

      final decoded = _decodeResponse(response);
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

      final detail = data['detail'];
      if (response.statusCode == 403 &&
          detail is Map<String, dynamic> &&
          detail['code'] == 'ACCOUNT_INACTIVE') {
        return WebAuthResult(
          success: false,
          message: _detailMessage(detail) ?? 'Tu cuenta fue desactivada.',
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

  static Future<WebAuthResult> changePassword({
    required String currentPassword,
    required String newPassword,
    String? confirmPassword,
  }) async {
    const expiredSession = 'Tu sesión venció. Vuelve a iniciar sesión.';
    final headers = authHeaders();
    if (!headers.containsKey('Authorization')) {
      return const WebAuthResult(success: false, message: expiredSession);
    }

    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/auth/change-password'),
            headers: headers,
            body: jsonEncode({
              'current_password': currentPassword,
              'new_password': newPassword,
              if (confirmPassword != null) 'confirm_password': confirmPassword,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        return const WebAuthResult(
          success: true,
          message: 'Contraseña actualizada correctamente.',
        );
      }

      final decoded = _decodeResponse(response);
      final detail = decoded is Map<String, dynamic> ? decoded['detail'] : null;
      final fallback = response.statusCode == 401
          ? expiredSession
          : 'No se pudo actualizar la contraseña.';
      return WebAuthResult(
        success: false,
        message: _detailMessage(detail) ?? _extractError(decoded, fallback),
      );
    } catch (_) {
      return const WebAuthResult(
        success: false,
        message: 'No se pudo conectar con el servidor para cambiar la contraseña.',
      );
    }
  }

  static Object? _decodeResponse(http.Response response) {
    if (response.bodyBytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      return null;
    }
  }

  static String? _detailMessage(Object? detail) {
    if (detail is Map<String, dynamic>) {
      final message = detail['message'];
      if (message is String && message.trim().isNotEmpty) return message;
    }
    return null;
  }

  static String _extractError(Object? body, String fallback) {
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
