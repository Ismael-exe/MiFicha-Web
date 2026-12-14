import 'package:flutter/material.dart';
import 'core/layout/web_home_shell.dart';
import 'core/theme/app_colors.dart';
import 'features/auth/presentation/screens/web_login_screen.dart';
import 'services/auth_service.dart';

void main() {
  runApp(const MiFichaWebApp());
}

class MiFichaWebApp extends StatefulWidget {
  const MiFichaWebApp({super.key});

  @override
  State<MiFichaWebApp> createState() => _MiFichaWebAppState();
}

class _MiFichaWebAppState extends State<MiFichaWebApp> {
  bool _isLoggedIn = false;

  UserRole _currentRole = UserRole.admin;
  String _currentEmail = '';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MiFicha Web',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.emeraldMuted,
          primary: AppColors.navyPrimary,
          secondary: AppColors.emeraldMuted,
          surface: AppColors.surfaceWhite,
        ),
        scaffoldBackgroundColor: AppColors.bgLight,
      ),
      home: _isLoggedIn
          ? WebHomeShell(
              role: _currentRole,
              userEmail: _currentEmail,
              onLogout: () {
                AuthService.logout();
                setState(() {
                  _isLoggedIn = false;
                  _currentEmail = '';
                  _currentRole = UserRole.admin;
                });
              },
            )
          : WebLoginScreen(
              onLoginSuccess: (role, email) {
                setState(() {
                  // Recibir el rol real enviado desde el login.
                  _currentRole = role;

                  // Guardar el correo de la cuenta autenticada.
                  _currentEmail = email;

                  // Entrar a la aplicación.
                  _isLoggedIn = true;
                });
              },
            ),
    );
  }
}