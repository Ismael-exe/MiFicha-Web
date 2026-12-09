/*import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/api_config.dart';

class AuthResult {
  final bool success;
  final String message;
  final String? role;

  const AuthResult({
    required this.success,
    required this.message,
    this.role,
  });
}

class AuthService {
  static String? accessToken;
  static String? currentRole;
  static String? currentEmail;

  static Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      // TODO [BACKEND]: Verificar CORS en FastAPI para permitir el origen de mificha_web.
      final response = await http.post(
        Uri.parse(ApiConfig.loginEndpoint),
        headers: ApiConfig.jsonHeaders(),
        body: jsonEncode({
          'email': email.trim(),
          'password': password,
        }),
      );

      final dynamic decoded =
          response.body.isNotEmpty ? jsonDecode(response.body) : {};
      final Map<String, dynamic> data =
          decoded is Map<String, dynamic> ? decoded : {};

      if (response.statusCode >= 200 && response.statusCode < 300) {
        // TODO [BACKEND]: Confirmar las claves exactas del JSON de /auth/login
        // (por ejemplo: access_token, role, o user.role).
        final token = data['access_token']?.toString() ??
            data['token']?.toString() ??
            '';
        final role = data['role']?.toString() ??
            (data['user'] is Map<String, dynamic>
                ? data['user']['role']?.toString()
                : null);

        // TODO [BACKEND]: Ajustar validación de roles según los roles definitivos
        // de administrador y médico en el backend.
        if (role == 'patient') {
          return const AuthResult(
            success: false,
            message:
                'Acceso denegado: este panel es solo para administración y médicos.',
          );
        }

        accessToken = token.isNotEmpty ? token : null;
        currentRole = role;
        currentEmail = email.trim();

        // TODO [PERSISTENCIA]: Guardar accessToken y currentRole si deseas mantener
        // la sesión al recargar la pestaña del navegador.

        return AuthResult(
          success: true,
          message: 'Sesión iniciada correctamente',
          role: role,
        );
      }

      final detail = data['detail']?.toString() ??
          data['message']?.toString() ??
          'Credenciales inválidas';
      return AuthResult(success: false, message: detail);
    } catch (_) {
      return const AuthResult(
        success: false,
        message:
            'No se pudo conectar con el servidor. Revisa que uvicorn esté activo y CORS habilitado.',
      );
    }
  }

  static Future<AuthResult> registerFirstAdmin({
    required String firstName,
    required String lastName,
    required String identityCard,
    required String birthDate, // Formato YYYY-MM-DD
    required String phone,
    required String email,
    required String password,
  }) async {
    // TODO [BACKEND]: Conectar cuando el backend acepte registrar el primer admin
    // sin android_id (cuando la BD está vacía) y bloquee registros públicos si
    // ya existe un administrador.
    try {
      final response = await http.post(
        Uri.parse(ApiConfig.usersEndpoint),
        headers: ApiConfig.jsonHeaders(),
        body: jsonEncode({
          'first_name': firstName.trim(),
          'last_name': lastName.trim(),
          'identity_card': identityCard.trim(),
          'birth_date': birthDate.trim(),
          'phone': phone.trim(),
          'email': email.trim(),
          'password': password,
          'role': 'admin',
        }),
      );

      final dynamic decoded =
          response.body.isNotEmpty ? jsonDecode(response.body) : {};
      final Map<String, dynamic> data =
          decoded is Map<String, dynamic> ? decoded : {};

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return const AuthResult(
          success: true,
          message: 'Administrador registrado. Ya puedes iniciar sesión.',
          role: 'admin',
        );
      }

      final detail = data['detail']?.toString() ??
          data['message']?.toString() ??
          'No se pudo registrar el administrador.';
      return AuthResult(success: false, message: detail);
    } catch (_) {
      return const AuthResult(
        success: false,
        message:
            'Endpoint de registro admin aún pendiente o sin conexión con el backend.',
      );
    }
  }

  static void logout() {
    accessToken = null;
    currentRole = null;
    currentEmail = null;
    // TODO [PERSISTENCIA]: Limpiar también el token guardado si usas almacenamiento persistente.
  }
}*/
//import '../../../core/api_config.dart';

class AuthResult {
  final bool success;
  final String message;
  final String? role;

  const AuthResult({
    required this.success,
    required this.message,
    this.role,
  });
}

class AuthService {
  static String? accessToken;
  static String? currentRole;
  static String? currentEmail;

  static Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    // Simulación temporal mientras el backend está apagado
    await Future.delayed(const Duration(milliseconds: 500));

    // TODO [BACKEND]: Reemplazar este bloque simulado por la llamada http.post
    // hacia ApiConfig.loginEndpoint cuando uvicorn y CORS estén activos.
    accessToken = 'mock_token_admin';
    currentRole = 'admin';
    currentEmail = email.trim();

    return const AuthResult(
      success: true,
      message: 'Sesión iniciada (modo vista previa)',
      role: 'admin',
    );
  }

  static Future<AuthResult> registerFirstAdmin({
    required String firstName,
    required String lastName,
    required String identityCard,
    required String birthDate,
    required String phone,
    required String email,
    required String password,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));

    // TODO [BACKEND]: Reemplazar este bloque simulado por http.post hacia
    // ApiConfig.usersEndpoint cuando el backend soporte el primer admin.
    return const AuthResult(
      success: true,
      message: 'Administrador registrado (modo vista previa).',
      role: 'admin',
    );
  }

  static void logout() {
    accessToken = null;
    currentRole = null;
    currentEmail = null;
  }
}