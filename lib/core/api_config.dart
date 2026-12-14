class ApiConfig {
  // Ajusta baseUrl si el backend corre en otro host/puerto o producción.
  static const String baseUrl = 'http://127.0.0.1:8000/api/v1';
  static const String adminUsersEndpoint = '$baseUrl/admin/users';

  static const String loginEndpoint = '$baseUrl/auth/login';
  static const String usersEndpoint = '$baseUrl/usuarios';
  static const String specialtiesEndpoint = '$baseUrl/especialidades';
  static const String servicesEndpoint = '$baseUrl/services';

  static Map<String, String> jsonHeaders({String? token}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }
}