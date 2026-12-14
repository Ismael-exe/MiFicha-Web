import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mificha_web/services/auth_service.dart';

http.Response _jsonResponse(int statusCode, Map<String, Object?> data) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(data)),
    statusCode,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Future<WebAuthResult> _loginWithResponse(http.Response response) {
  return http.runWithClient(
    () => AuthService.login(email: 'persona@example.test', password: 'ejemplo'),
    () => MockClient((_) async => response),
  );
}

void main() {
  tearDown(AuthService.logout);

  test('muestra el mensaje de una cuenta desactivada en un 403', () async {
    final result = await _loginWithResponse(
      _jsonResponse(403, {
        'detail': {
          'code': 'ACCOUNT_INACTIVE',
          'message': 'Tu cuenta fue desactivada por administración.',
        },
      }),
    );

    expect(result.success, isFalse);
    expect(result.message, 'Tu cuenta fue desactivada por administración.');
    expect(AuthService.accessToken, isNull);
  });

  test('usa el aviso predeterminado si falta el mensaje de desactivación',
      () async {
    final result = await _loginWithResponse(
      _jsonResponse(403, {
        'detail': {'code': 'ACCOUNT_INACTIVE'},
      }),
    );

    expect(result.success, isFalse);
    expect(result.message, 'Tu cuenta fue desactivada.');
  });

  test('mantiene genérico el mensaje de un 401 en el inicio de sesión', () async {
    final result = await _loginWithResponse(
      _jsonResponse(401, {
        'detail': {
          'code': 'ACCOUNT_INACTIVE',
          'message': 'Tu cuenta fue desactivada.',
        },
      }),
    );

    expect(result.success, isFalse);
    expect(result.message, 'Credenciales inválidas.');
    expect(AuthService.accessToken, isNull);
  });

  test('mantiene el acceso para médicos y administradores activos', () async {
    for (final role in ['doctor', 'admin']) {
      final result = await _loginWithResponse(
        _jsonResponse(200, {'access_token': 'token-de-prueba', 'role': role}),
      );

      expect(result.success, isTrue);
      expect(result.role, role);
      expect(AuthService.authHeaders()['Authorization'], 'Bearer token-de-prueba');
    }
  });

  test('envía los campos y el token al cambiar la contraseña', () async {
    AuthService.accessToken = 'token-de-prueba';
    http.Request? request;
    final result = await http.runWithClient(
      () => AuthService.changePassword(
        currentPassword: 'clave anterior',
        newPassword: 'clave nueva',
        confirmPassword: 'clave nueva',
      ),
      () => MockClient((sent) async {
        request = sent;
        return _jsonResponse(200, {'must_change_password': false});
      }),
    );

    expect(result.success, isTrue);
    expect(request?.method, 'POST');
    expect(request?.url.path, '/api/v1/auth/change-password');
    expect(request?.headers['authorization'], 'Bearer token-de-prueba');
    expect(jsonDecode(request!.body), {
      'current_password': 'clave anterior',
      'new_password': 'clave nueva',
      'confirm_password': 'clave nueva',
    });
  });

  test('informa cuando el backend rechaza la contraseña actual', () async {
    AuthService.accessToken = 'token-de-prueba';
    final result = await http.runWithClient(
      () => AuthService.changePassword(
        currentPassword: 'clave incorrecta',
        newPassword: 'clave nueva',
      ),
      () => MockClient((_) async => _jsonResponse(400, {
        'detail': {'message': 'La contraseña actual es incorrecta.'},
      })),
    );

    expect(result.success, isFalse);
    expect(result.message, 'La contraseña actual es incorrecta.');
  });

  test('omite la confirmación opcional y avisa si la sesión venció', () async {
    AuthService.accessToken = 'token-de-prueba';
    http.Request? request;
    final result = await http.runWithClient(
      () => AuthService.changePassword(
        currentPassword: 'clave anterior',
        newPassword: 'clave nueva',
      ),
      () => MockClient((sent) async {
        request = sent;
        return _jsonResponse(401, {});
      }),
    );

    expect(result.success, isFalse);
    expect(result.message, 'Tu sesión venció. Vuelve a iniciar sesión.');
    final body = jsonDecode(request!.body) as Map<String, dynamic>;
    expect(body.containsKey('confirm_password'), isFalse);
  });
}
